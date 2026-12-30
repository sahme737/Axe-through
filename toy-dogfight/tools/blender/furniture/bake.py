"""Furniture and still props: one mesh each, one set of pictures (Color, Normal, Roughness, Metalness) for each group of things.
  python3 bake.py <group> [--size 1024] [--work build/furniture] [--out DIR]   (then tools/blender/pictures.py brings it to the upload folder) [--quick]
A group is a module with THINGS = {piece: function -> [Prim, ...]} in the frame the builder in the game uses, SIZE, REACH (how far shade
reaches, studs). Writes <work>/<group>.json (for tools/story/shots.mjs), <group>_<map>.png, <out>/<group>.glb (turned half round, as Studio
wants it), and <work>/<group>.txt with the lines for Config/Models (tools/paste_ids.py --slots)."""
import argparse, importlib, json, math, os, sys, time, types
from multiprocessing import get_context
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE); ROOT = os.path.abspath(HERE + "/../../..")
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
F = np.float32

def cull(prims):
    """triangles that lie inside another solid piece: nobody sees them"""
    keep = [np.ones(len(p.f), bool) for p in prims]; box = [(p.v.min(0), p.v.max(0)) for p in prims]; tree = [BVHTree.FromPolygons(p.v.tolist(), p.f.tolist()) if p.solid else None for p in prims]
    def inside(t, q):
        near = t.find_nearest(Vector(q)); return near[0] is not None and (Vector(q) - near[0]).dot(near[1]) < -.004
    for i, p in enumerate(prims):
        for j, o in enumerate(prims):
            if i == j or tree[j] is None or (box[i][0] > box[j][1]).any() or (box[i][1] < box[j][0]).any(): continue
            vin = ((p.v > box[j][0]) & (p.v < box[j][1])).all(1); cand = np.nonzero(keep[i] & vin[p.f].all(1))[0]
            if not len(cand): continue
            ins = {k: inside(tree[j], p.v[k]) for k in np.unique(p.f[cand])}
            for t in cand:
                if all(ins[k] for k in p.f[t]) and inside(tree[j], p.v[p.f[t]].mean(0)): keep[i][t] = False
    return keep

_D = None
def unseen(prims, keep, reach):
    """triangles from which no way leads out: between two books, under a foot"""
    global _D
    if _D is None: i = np.arange(26) + .5; z = i / 26; a = i * 2.399963; r = np.sqrt(1 - z * z); _D = np.stack([r * np.cos(a), r * np.sin(a), z], 1)
    V = np.concatenate([p.v for p in prims]); at = np.cumsum([0] + [len(p.v) for p in prims]); T = np.concatenate([p.f + a for p, a in zip(prims, at)]); tree = BVHTree.FromPolygons(V.tolist(), T.tolist())
    for i, p in enumerate(prims):
        if getattr(p, 'ghost', False): continue
        for t in np.nonzero(keep[i])[0]:
            q = p.v[p.f[t]]; n = np.cross(q[1] - q[0], q[2] - q[0]); a = np.linalg.norm(n)
            if a < 1e-9: continue
            n = n / a; u = np.cross(n, [1, 0, 0] if abs(n[0]) < .8 else [0, 1, 0]); u /= np.linalg.norm(u); w = np.cross(n, u); m = q.mean(0); out = False
            for s in (m, m * .5 + q[0] * .5, m * .5 + q[1] * .5, m * .5 + q[2] * .5, m * .08 + q[0] * .92, m * .08 + q[1] * .92, m * .08 + q[2] * .92, m * .06 + (q[0] + q[1]) * .47, m * .06 + (q[1] + q[2]) * .47, m * .06 + (q[0] + q[2]) * .47):
                o = Vector(s + n * .006)
                for d in _D:
                    if tree.ray_cast(o, Vector(u * d[0] + w * d[1] + n * d[2]), reach)[0] is None: out = True; break
                if out: break
            if not out: keep[i][t] = False

def normals_of(p):
    n = corner_normals(p.v, p.f, p.crease)
    if hasattr(p, "puff"): n = n * .35 + np.asarray(p.puff) * .65; n /= np.linalg.norm(n, axis=2, keepdims=True) + 1e-12           # a leaf takes the light like the round of leaves it is on
    return n

def corner_normals(v, f, crease):
    a, b, c = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]; n = np.cross(b - a, c - a); area = np.linalg.norm(n, axis=1); n = n / (area[:, None] + 1e-12); out = np.repeat(n[:, None], 3, 1); at = [[] for _ in v]
    for i, t in enumerate(f):
        for k in range(3): at[t[k]].append((i, k))
    cos = math.cos(math.radians(crease))
    for corners in at:
        if not corners: continue
        I = np.array([i for i, _ in corners]); N = n[I]; w = area[I]
        near = (N @ N.T) >= cos; S = (near * w[None]) @ N; S /= np.linalg.norm(S, axis=1, keepdims=True) + 1e-12
        for (i, k), s in zip(corners, S): out[i, k] = s
    return out

def mesh_of(name, V, T, N=None, uv=None):
    m = bpy.data.meshes.new(name); m.from_pydata([(x, -z, y) for x, y, z in V], [], T.tolist()); m.polygons.foreach_set("use_smooth", [True] * len(T)); m.uv_layers.new(name="UVMap")
    if uv is not None: m.uv_layers[0].data.foreach_set("uv", np.asarray(uv, F).ravel())
    if N is not None: m.normals_split_custom_set([(x, -z, y) for x, y, z in N.reshape(-1, 3)])
    m.update(); o = bpy.data.objects.new(name, m); bpy.context.scene.collection.objects.link(o); return o

def unwrap(prims):
    V = np.concatenate([p.v for p in prims]); at = np.cumsum([0] + [len(p.v) for p in prims]); T = np.concatenate([p.f + a for p, a in zip(prims, at)]); own = np.concatenate([[i] * len(p.f) for i, p in enumerate(prims)])
    o = mesh_of("uv", V, T); bpy.context.view_layer.objects.active = o; o.select_set(True); bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(62), island_margin=0, area_weight=.3, correct_aspect=False, scale_to_bounds=False); bpy.ops.uv.select_all(action="SELECT"); bpy.ops.uv.average_islands_scale(); bpy.ops.object.mode_set(mode="OBJECT")
    uv = np.empty(len(T) * 6, F); o.data.uv_layers[0].data.foreach_get("uv", uv); uv = uv.reshape(-1, 3, 2) * np.array([prims[i].den for i in own], F)[:, None, None]; o.data.uv_layers[0].data.foreach_set("uv", uv.ravel())
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.select_all(action="SELECT"); bpy.ops.uv.pack_islands(rotate=True, scale=True, margin_method="FRACTION", margin=.0016, shape_method="CONCAVE"); bpy.ops.object.mode_set(mode="OBJECT")
    o.data.uv_layers[0].data.foreach_get("uv", uv2 := np.empty(len(T) * 6, F)); bpy.data.objects.remove(o); return own, uv2.reshape(-1, 3, 2)

def ao_picture(size, samples, reach, stage):
    s = bpy.context.scene; s.render.engine = "CYCLES"; s.cycles.device = "CPU"; s.cycles.samples = samples; s.world = s.world or bpy.data.worlds.new("w"); s.world.light_settings.distance = reach
    im = bpy.data.images.new("ao", size, size, float_buffer=True); im.generated_color = (-1, -1, -1, 1); mat = bpy.data.materials.new("ao"); mat.use_nodes = True; n = mat.node_tree.nodes.new("ShaderNodeTexImage"); n.image = im; mat.node_tree.nodes.active = n
    bpy.ops.object.select_all(action="DESELECT"); show = []
    for o, baked in stage:
        if baked: o.data.materials.clear(); o.data.materials.append(mat); o.select_set(True); show.append(o)
    bpy.context.view_layer.objects.active = show[0]; bpy.ops.object.bake(type="AO", margin=0, use_clear=False)   # a margin would run over the neighbours
    a = np.empty(size * size * 4, F); im.pixels.foreach_get(a); a = a.reshape(size, size, 4)[:, :, 0]
    from scipy.ndimage import distance_transform_edt
    near = distance_transform_edt(a < 0, return_distances=False, return_indices=True); return a[near[0], near[1]]

def job(k):
    p, c = JOBS[k]; return k, p.paint(c)

def main():
    global JOBS
    ap = argparse.ArgumentParser(); ap.add_argument("group"); ap.add_argument("--size", type=int); ap.add_argument("--work", default=ROOT + "/build/furniture"); ap.add_argument("--out", default=ROOT + "/build/furniture"); ap.add_argument("--quick", action="store_true"); ap.add_argument("--only", default="")
    A = ap.parse_args(); G = importlib.import_module(A.group) if os.path.exists(f'{HERE}/{A.group}.py') else importlib.import_module('cast').module(A.group); size = A.size or G.SIZE; size = size // 2 if A.quick else size; over = 1 if A.quick else 2; os.makedirs(A.work, exist_ok=True); t0 = time.time()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    things, prims, shade_only = {}, [], {}
    for name, fn in G.THINGS.items():
        if A.only and name not in A.only.split(","): continue
        L = [p for p in fn() if len(p.f)]
        for i, p in enumerate(L): p.seed = p.seed or 1 + (len(name) * 7 + i * 13) % 97
        keep = cull(L); unseen(L, keep, getattr(G, "OUT", G.REACH * 6)); things[name] = L
        for p, k in zip(L, keep):
            p.keep = k | getattr(p, 'whole', False)
            if getattr(G, 'HIDE', None) and not getattr(p, 'ghost', False): p.keep &= ~G.HIDE(name, p)
            p.mine = p.keep.copy()
        shade_only[name] = [p for p in L if getattr(p, 'ghost', False)]; things[name] = L = [p for p in L if not getattr(p, 'ghost', False)]
    every = [p for L in things.values() for p in L]
    for p in every:
        if p.src is not None: assert hasattr(p.src, "keep"), "the first of the twins must be in the group"; p.src.keep |= p.keep         # what one of the two shows, both have a picture of
    for p in every:
        if p.src is not None: p.keep = p.src.keep
    for p in every: p.f = p.f[p.keep]; p.sub = p.mine[p.keep]                                                      # sub: what this one shows of the picture it shares
    things = {n: [p for p in L if len(p.f)] for n, L in things.items()}; prims = [p for L in things.values() for p in L if p.src is None]
    if getattr(G, "PLAIN", False): return plain(A, things)
    own, uv = unwrap(prims); start = np.cumsum([0] + [len(p.f) for p in prims]); print("unwrapped", len(prims), "pieces", round(time.time() - t0), "s", flush=True)
    for i, p in enumerate(prims): p.uv = uv[start[i]:start[i + 1]]; p.N = normals_of(p)
    out, lines, stage, shift = {}, [], [], 0; whole = {}
    for name, L in things.items():
        V, T, N, U, n = [], [], [], [], 0
        for p in L:
            if p.src is not None: p.N = normals_of(p); p.uv = p.src.uv[:, ::-1] if getattr(p, "flipped", False) else p.src.uv
            V.append(p.v); T.append(p.f[p.sub] + n); N.append(p.N[p.sub]); U.append(p.uv[p.sub]); n += len(p.v)
        for baked in (True, False):
            idx = [i for i, p in enumerate(L) if (p.src is None) == baked]
            if idx: m = np.cumsum([0] + [len(L[i].v) for i in idx]); o = mesh_of(name, np.concatenate([V[i] for i in idx]), np.concatenate([L[i].f + a for i, a in zip(idx, m)]), np.concatenate([L[i].N for i in idx]), np.concatenate([L[i].uv for i in idx])); o.location.x = shift; stage.append((o, baked))
        for g in shade_only[name]: o = mesh_of("ghost", g.v, g.f); o.location.x = shift; stage.append((o, False))
        V, T, N, U = map(np.concatenate, (V, T, N, U)); seen, k = np.unique(T, return_inverse=True); V, T = V[seen], k.reshape(-1, 3); lo, hi = V.min(0), V.max(0); shift += (hi - lo).max() * 2 + G.REACH * 3; whole[name] = (V, T, N, U, (lo + hi) / 2); mid = (lo + hi) / 2; slot = getattr(G, "SLOT", {}).get(name, "Baked"); key = f"{A.group}_{name}_{slot}"; s = hi - lo
        P = ((V - mid) / s)[T].reshape(-1, 3); out[key] = dict(p=np.round(P, 5).ravel().tolist(), n=np.round(N.reshape(-1, 3) * s / (np.linalg.norm(N.reshape(-1, 3) * s, axis=1, keepdims=True) + 1e-9), 4).ravel().tolist(), u=np.round(U.reshape(-1, 2), 5).ravel().tolist(), t=len(T))
        v3 = lambda a: "v3(" + ", ".join(f"{x:.3f}".rstrip("0").rstrip(".") for x in a) + ")"; lines.append(f'\t{key} = {{ set = "{A.group}", piece = "{name}", slot = "{slot}", size = {v3(s)}, center = {v3(mid)} }},'); print(f"  {name}: {len(T)} triangles, {len(L)} pieces, {np.round(s, 1)}", flush=True)
    ao = ao_picture(size, 8 if A.quick else getattr(G, 'RAYS', 40), G.REACH, stage); print("shade", round(time.time() - t0), "s", flush=True)
    # every texel: which triangle, where on it
    Z = size * over; tri = np.full((Z, Z), -1, np.int32); bary = np.zeros((Z, Z, 3), F); X = uv * Z - .5
    for i, t in enumerate(X):
        lo = np.maximum(np.floor(t.min(0)).astype(int) - 1, 0); hi = np.minimum(np.ceil(t.max(0)).astype(int) + 2, Z); d = (t[1, 1] - t[2, 1]) * (t[0, 0] - t[2, 0]) + (t[2, 0] - t[1, 0]) * (t[0, 1] - t[2, 1])
        if abs(d) < 1e-9: continue
        x, y = np.meshgrid(np.arange(lo[0], hi[0]), np.arange(lo[1], hi[1])); a = ((t[1, 1] - t[2, 1]) * (x - t[2, 0]) + (t[2, 0] - t[1, 0]) * (y - t[2, 1])) / d; b = ((t[2, 1] - t[0, 1]) * (x - t[2, 0]) + (t[0, 0] - t[2, 0]) * (y - t[2, 1])) / d; c = 1 - a - b; s = (a >= -.01) & (b >= -.01) & (c >= -.01); tri[y[s], x[s]] = i; bary[y[s], x[s]] = np.stack([a[s], b[s], c[s]], 1)
    Y, Xs = np.nonzero(tri >= 0); I = tri[Y, Xs]; W = bary[Y, Xs]; print("filled", round(len(I) / Z / Z, 2), flush=True); sample = ao[Y // over, Xs // over]; JOBS = []; idx = []
    order = np.argsort(own[I], kind="stable"); cuts = np.searchsorted(own[I][order], np.arange(len(prims) + 1))
    for k, p in enumerate(prims):
        s = order[cuts[k]:cuts[k + 1]]
        for part in np.array_split(s, max(1, len(s) // 150000)):
            if not len(part): continue
            t = p.f[I[part] - start[k]]; w = W[part][:, :, None]; g = lambda a: (a[t] * w).sum(1).astype(F); nn = (p.N[I[part] - start[k]] * w).sum(1); JOBS.append((p, types.SimpleNamespace(l=g(p.l), p=g(p.v), n=nn / (np.linalg.norm(nn, axis=1, keepdims=True) + 1e-9), e=(p.e[t] * W[part]).sum(1).astype(F), ao=1 - (1 - sample[part]) * p.ao, seed=p.seed))); idx.append(part)
    C, R, M, H = np.zeros((len(I), 3), F), np.zeros(len(I), F), np.zeros(len(I), F), np.zeros(len(I), F)
    with get_context("fork").Pool(4) as pool:
        for k, (a, b, c, h) in pool.imap_unordered(job, range(len(JOBS)), 1): s = idx[k]; C[s], R[s], M[s], H[s] = a, b, c, h
    C = C * (.4 + .6 * np.concatenate([j[1].ao for j in JOBS])[np.argsort(np.concatenate(idx))])[:, None]
    if any(getattr(p, "tint", 0) for p in prims):                                                 # the game's colour shows through: the picture only darkens and lightens it
        C = np.concatenate([C, np.full((len(C), 1), 255, F)], 1)
        for k, p in enumerate(prims):
            if not getattr(p, "tint", 0): continue
            s = order[cuts[k]:cuts[k + 1]]; q = C[s, :3].mean(1) / p.tint; a = np.where(q < 1, 1 - q, (q - 1) * .8).clip(0, 1); C[s, :3] = np.where(q < 1, 0, 255)[:, None]; C[s, 3] = a * 255
    # height -> normal, in the picture itself: how many studs a texel is wide is known for each triangle
    from scipy.ndimage import distance_transform_edt
    near = distance_transform_edt(tri < 0, return_distances=False, return_indices=True)
    def spread(v): im = np.zeros((Z, Z, v.shape[1] if v.ndim > 1 else 1), F); im[Y, Xs] = v.reshape(len(v), -1); return im[near[0], near[1]]
    P3 = np.concatenate([p.v[p.f] for p in prims]); d1, d2 = uv[:, 1] - uv[:, 0], uv[:, 2] - uv[:, 0]; e1, e2 = P3[:, 1] - P3[:, 0], P3[:, 2] - P3[:, 0]; det = d1[:, 0] * d2[:, 1] - d1[:, 1] * d2[:, 0]; det = np.where(np.abs(det) < 1e-12, 1e-12, det)
    pu = np.linalg.norm((e1 * d2[:, 1:2] - e2 * d1[:, 1:2]) / det[:, None], axis=1) / Z; pv = np.linalg.norm((e2 * d1[:, 0:1] - e1 * d2[:, 0:1]) / det[:, None], axis=1) / Z
    Hi = spread(H)[:, :, 0]; own_t = np.where(tri >= 0, own[tri], -1); gx = np.zeros_like(Hi); gy = np.zeros_like(Hi); same = (own_t[:, 2:] == own_t[:, :-2]) & (tri[:, 2:] >= 0); gx[:, 1:-1] = np.where(same, (Hi[:, 2:] - Hi[:, :-2]) / 2, 0); same = (own_t[2:] == own_t[:-2]) & (tri[2:] >= 0); gy[1:-1] = np.where(same, (Hi[2:] - Hi[:-2]) / 2, 0)
    nx, ny = -gx[Y, Xs] / np.maximum(pu[I], 1e-6), -gy[Y, Xs] / np.maximum(pv[I], 1e-6); q = np.hypot(nx, ny); lim = np.minimum(1, 1.4 / np.maximum(q, 1e-6)); TN = np.stack([nx * lim, ny * lim, np.ones(len(nx), F)], 1); TN /= np.linalg.norm(TN, axis=1, keepdims=True)
    from PIL import Image
    def save(kind, v):
        im = spread(v).reshape(size, over, size, over, -1).mean((1, 3))
        if kind == "Normal": im = (im / (np.linalg.norm(im, axis=2, keepdims=True) + 1e-9) * .5 + .5) * 255
        im = np.clip(im[::-1] + .5, 0, 255).astype(np.uint8); Image.fromarray(im[:, :, 0] if im.shape[2] == 1 else im).save(f"{A.work}/{A.group}_{kind}.png", optimize=not A.quick)
    save("Color", C); save("Roughness", R[:, None].clip(.05, 1) * 255); getattr(G, "NORMAL", True) and save("Normal", TN)
    if getattr(G, "METAL", True): save("Metalness", M[:, None] * 255)
    json.dump(out, open(f"{A.work}/{A.group}.json", "w"), separators=(",", ":")); open(f"{A.work}/{A.group}.txt", "w").write("\n".join(lines) + "\n")
    if not A.quick and not A.only: glb(A, whole, slots=getattr(G, "SLOT", {}))
    print("done", round(time.time() - t0), "s,", sum(o["t"] for o in out.values()), "triangles")

def plain(A, things):
    """meshes without pictures: the part's own colour shows (curtains in the colour of the room)"""
    out, lines, whole = {}, [], {}; v3 = lambda a: "v3(" + ", ".join(f"{x:.3f}".rstrip("0").rstrip(".") for x in a) + ")"
    for name, L in things.items():
        V = np.concatenate([p.v for p in L]); at = np.cumsum([0] + [len(p.v) for p in L]); T = np.concatenate([p.f + a for p, a in zip(L, at)]); N = np.concatenate([corner_normals(p.v, p.f, p.crease) for p in L]); lo, hi = V.min(0), V.max(0); mid, s = (lo + hi) / 2, hi - lo; key = f"{A.group}_{name}_Plain"
        n = N.reshape(-1, 3) * s; out[key] = dict(p=np.round(((V - mid) / s)[T].reshape(-1, 3), 5).ravel().tolist(), n=np.round(n / (np.linalg.norm(n, axis=1, keepdims=True) + 1e-9), 4).ravel().tolist(), u=[0] * (len(T) * 6), t=len(T)); lines.append(f'\t{key} = {{ set = "{A.group}", piece = "{name}", slot = "Plain", size = {v3(s)}, center = {v3(mid)} }},'); whole[name] = (V, T, N, np.zeros((len(T), 3, 2)), mid); print(f"  {name}: {len(T)} triangles {np.round(s, 1)}")
    json.dump(out, open(f"{A.work}/{A.group}.json", "w"), separators=(",", ":")); open(f"{A.work}/{A.group}.txt", "w").write("\n".join(lines) + "\n"); glb(A, whole, "Plain")

def glb(A, whole, slot="Baked", slots={}):
    import shutil
    os.makedirs(A.out, exist_ok=True); bpy.ops.wm.read_factory_settings(use_empty=True); turn = np.array([-1, 1, -1])
    for name, (V, T, N, U, mid) in whole.items(): mesh_of(f"{A.group}_{name}_{slots.get(name, slot)}", V * turn, T, N * turn, U).select_set(True)
    path = f"{A.out}/{A.group}.glb"; bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_materials="NONE", export_animations=False); bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=path)
    for name, (V, T, N, U, mid) in whole.items():
        o = bpy.data.objects[f"{A.group}_{name}_{slots.get(name, slot)}"]; s = np.ptp(V, axis=0); d = o.dimensions; assert abs(d.x - s[0]) + abs(d.y - s[2]) + abs(d.z - s[1]) < .02, (name, d[:], s); assert len(o.data.polygons) == len(T), (name, len(o.data.polygons), len(T))
    for k in ("Color", "Normal", "Roughness", "Metalness"):
        if A.out != A.work and os.path.exists(f"{A.work}/{A.group}_{k}.png"): shutil.copy(f"{A.work}/{A.group}_{k}.png", A.out)

if __name__ == "__main__": main()
