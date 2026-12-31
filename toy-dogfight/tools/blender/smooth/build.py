"""Shape -> what the game loads: few triangles, one set of pictures (Color, Normal, Roughness, Metalness) per figure.
python3 build.py <figure> [out dir = $SMOOTH_WORK or /tmp/smooth] [--size 1024] [--over 2]
Writes <figure>.npz (vertices, faces, uv per joint; Roblox axes, origin = the joint) and <figure>_<map>.png.
The pictures come straight from the distance functions: true normals, shade in the hollows, wear on the edges."""
import os
os.environ.setdefault("OPENBLAS_NUM_THREADS", "1")
import argparse, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sdf import *
import names as names_
from multiprocessing import Pool
ap = argparse.ArgumentParser(); ap.add_argument("figure"); ap.add_argument("out", nargs="?", default=os.environ.get("SMOOTH_WORK", "/tmp/smooth")); ap.add_argument("--size", type=int, default=1024); ap.add_argument("--over", type=int, default=2); ap.add_argument("--h", type=float, default=.011)
A = ap.parse_args(); fig = names_.load(A.figure); SAME = getattr(fig, "SAME", {}); GLOW = getattr(fig, "GLOW", {}); SHADE = getattr(fig, "SHADE", {}); os.makedirs(A.out, exist_ok=True)
names = [n for n in fig.PIECES if n not in SAME]

def collapse(o, k, n):
    import bpy
    d = o.modifiers.new("s", "DECIMATE"); d.ratio = k; d.use_collapse_triangulate = True; m = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); o.modifiers.clear(); o.data = m
    v = np.empty(len(m.vertices) * 3, F); m.vertices.foreach_get("co", v); v = v.reshape(-1, 3); v -= evaluate(fig.PIECES[n], v)[0][:, None].clip(-.01, .01) * normal(fig.PIECES[n], v); m.vertices.foreach_set("co", v.ravel()); m.update()

def shape(n):
    import bpy
    fine = getattr(fig, "FINE", {}).get(n, 1); v, f = surface(fig.PIECES[n], *fig.BOX[n], A.h * fine * (.7 if n in ("skull", "head", "jaw", "eyes") or n[:4] in ("brow", "fore") else 1))
    m = bpy.data.meshes.new(n); m.from_pydata(v.tolist(), [], f.tolist()); o = bpy.data.objects.new(n, m); bpy.context.scene.collection.objects.link(o)
    # hidden inside another surface of the same piece: marching cubes has already dropped it. Loose crumbs go here
    import bmesh
    b = bmesh.new(); b.from_mesh(m); seen = set(); crumbs = []
    for s in b.verts:
        if s in seen: continue
        st, isle = [s], [s]; seen.add(s)
        while st:
            for e in st.pop().link_edges:
                for w in e.verts:
                    if w not in seen: seen.add(w); st.append(w); isle.append(w)
        if len(isle) < 60: crumbs += isle
    bmesh.ops.delete(b, geom=crumbs, context="VERTS"); b.to_mesh(m); b.free()
    care = getattr(fig, "CARE", {}).get(n)                                                # 0..1: where the triangles may go first
    # in steps, back onto the surface after each: one long collapse from slivers of marching cubes tears thin things
    b = bmesh.new(); b.from_mesh(m); bmesh.ops.remove_doubles(b, verts=b.verts, dist=A.h * fine * .12); bmesh.ops.dissolve_degenerate(b, dist=A.h * fine * .05, edges=b.edges); bmesh.ops.triangulate(b, faces=b.faces); b.to_mesh(m); b.free()
    for _ in range(8):
        k = len(m.polygons)
        if k <= fig.TRIS[n] * 5: break
        collapse(o, max(.4, fig.TRIS[n] * 4 / k), n); m = o.data
        if len(m.polygons) > k * .95: break
    m.shade_smooth(); d = o.modifiers.new("d", "DECIMATE"); d.ratio = fig.TRIS[n] / max(len(m.polygons), 1); d.use_collapse_triangulate = True
    if care:
        p = np.array([q.co[:] for q in m.vertices], F); g = o.vertex_groups.new(name="g"); w = 1 - .85 * np.clip(care(p), 0, 1); q = (w * 10).astype(int)
        for k in range(1, 11): g.add(np.nonzero(q == k)[0].tolist(), k / 10, "REPLACE")
        d.vertex_group = "g"; d.vertex_group_factor = 1
    bpy.context.view_layer.update(); e = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    V = np.array([q.co[:] for q in e.vertices], F); T = np.array([q.vertices[:] for q in e.polygons], np.int32)
    ok = (T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 0] != T[:, 2]); T = T[ok]; T = T[np.sort(np.unique(np.sort(T, 1), axis=0, return_index=True)[1])]  # no double triangles: Blender would drop them later and shift the uv
    for _ in range(3): V -= evaluate(fig.PIECES[n], V)[0][:, None].clip(-.02, .02) * normal(fig.PIECES[n], V)  # back onto the true surface
    if getattr(fig, "HIDE", False):                                                        # what is buried in the other pieces is never seen
        rest = [fn for q, d in fig.PIECES.items() if q != n and not q.startswith("cockpit") and "Stripe" not in q for fn in d.values()]; T = T[~(np.min([fn(V) for fn in rest], axis=0) < (-.006 if "Stripe" in n else -.06))[T].all(1)]; use, T = np.unique(T, return_inverse=True); V, T = V[use], T.reshape(-1, 3).astype(np.int32)
    return n, V, T

def flat_(uv, V, T, E, G):
    """triangles that Blender could not lay out (all on one point), as groups of neighbours that look the same way"""
    a, b = uv[:, 1] - uv[:, 0], uv[:, 2] - uv[:, 0]; A = np.abs(a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0]); q = V[T]; N = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]); B = np.linalg.norm(N, axis=1); k = A / np.maximum(B, 1e-12)
    bad = (k < np.median(k) * 1e-2) & (B > 1e-9); near = {}
    for f in E.values():
        if len(f) == 2 and bad[f[0]] and bad[f[1]] and G[f[0]] == G[f[1]]: near.setdefault(f[0], []).append(f[1]); near.setdefault(f[1], []).append(f[0])
    left, out = set(np.nonzero(bad)[0].tolist()), []
    while left:
        i = left.pop(); st, g, n = [i], [i], N[i] / B[i]
        while st:
            for x in near.get(st.pop(), ()):
                if x in left and N[x] @ n > .35 * B[x]: left.discard(x); st.append(x); g.append(x)
        out.append(np.array(g))
    return out

def unwrap(got):
    import bpy
    V, T, P, at = [], [], [], 0
    for i, (n, v, t) in enumerate(got):
        if n in GLOW: continue
        V.append(v); T.append(t + at); P += [i] * len(t); at += len(v)
    V, T, P = np.concatenate(V), np.concatenate(T), np.array(P); m = bpy.data.meshes.new("all"); m.from_pydata(V.tolist(), [], T.tolist()); m.shade_smooth(); m.uv_layers.new(name="u")
    o = bpy.data.objects.new("all", m); bpy.context.scene.collection.objects.link(o); bpy.context.view_layer.objects.active = o; o.select_set(True)
    from islands import islands, folded, stretched
    G, E = islands(V, T, P, .78)
    for least in (.86, .92, .96, .98, None):                                               # a group that folds over itself is cut finer and laid flat again
        for e in m.edges: f = E.get(tuple(sorted(e.vertices)), []); e.use_seam = bool(len(f) != 2 or G[f[0]] != G[f[1]])
        bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.unwrap(method="ANGLE_BASED", margin=.001); bpy.ops.object.mode_set(mode="OBJECT")
        uv = np.empty(len(T) * 6, F); m.uv_layers[0].data.foreach_get("uv", uv); bad = sorted(set(folded(uv.reshape(-1, 3, 2), G)) | set(stretched(uv.reshape(-1, 3, 2), V, T, G))); print("groups", len(set(G.tolist())), "folded", len(bad), flush=True)
        if not bad or least is None: break
        for g in bad: s = np.nonzero(G == g)[0]; q, _ = islands(V, T[s], P[s], least); G[s] = s[q]
    uv = uv.reshape(-1, 3, 2)
    for g in flat_(uv, V, T, E, G):                                                        # seen from straight ahead then
        q = V[T[g]]; n = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]).sum(0); n /= np.linalg.norm(n) + 1e-9; a = np.cross((0, 1, 0) if abs(n[1]) < .9 else (1, 0, 0), n); a /= np.linalg.norm(a); uv[g] = np.stack([q @ a, q @ np.cross(n, a)], -1) * .1 + .2 + .001 * g[0]; print("laid flat", len(g), flush=True)
    m.uv_layers[0].data.foreach_set("uv", uv.astype(F).ravel())
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.select_all(action="SELECT"); bpy.ops.uv.average_islands_scale(); bpy.ops.object.mode_set(mode="OBJECT")
    uv = np.empty(len(T) * 6, F); m.uv_layers[0].data.foreach_get("uv", uv); uv = uv.reshape(-1, 3, 2) * np.array([fig.SIZE.get(got[i][0], 1) for i in P], F)[:, None, None]; m.uv_layers[0].data.foreach_set("uv", uv.ravel())
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.select_all(action="SELECT"); bpy.ops.uv.pack_islands(rotate=True, scale=True, margin_method="FRACTION", margin=.002, shape_method="CONCAVE"); bpy.ops.object.mode_set(mode="OBJECT")
    m.calc_tangents(uvmap="u"); L = len(m.loops); uv = np.empty(L * 2, F); m.uv_layers[0].data.foreach_get("uv", uv); tan = np.empty(L * 3, F); m.loops.foreach_get("tangent", tan); s = np.empty(L, F); m.loops.foreach_get("bitangent_sign", s); nn = np.empty(L * 3, F); m.loops.foreach_get("normal", nn)
    return V, T, P, uv.reshape(-1, 3, 2), tan.reshape(-1, 3, 3), s.reshape(-1, 3), nn.reshape(-1, 3, 3)

def paint(job):
    n, p, N, T, S = job; piece = fig.PIECES[n]; q = p.copy()
    for _ in range(3): d, k = evaluate(piece, q); g = normal(piece, q); q -= np.clip(d, -.02, .02)[:, None] * g
    far = np.linalg.norm(q - p, axis=1) > .05; q[far] = p[far]
    if getattr(fig, "CAGE", 0):                                                            # as seen from straight above the triangle: edges of thin trim stay straight
        t = np.full(len(p), fig.CAGE, F); x = p + N * t[:, None]; d = evaluate(piece, x)[0]; ok = d > .003
        for _ in range(14): t -= np.where(ok & (np.abs(d) > .0008), d, 0) * .9; d = evaluate(piece, p + N * t[:, None])[0]
        ok &= (np.abs(d) < .004) & (t > -fig.CAGE); q[ok] = (p + N * t[:, None])[ok]
    d, k = evaluate(piece, q); names_ = list(piece); e = .003; g = np.zeros_like(q); lap = np.zeros(len(q), F); G = np.zeros_like(q); shade = SHADE.get(n); alt = None
    if shade is not None: alt = np.abs(evaluate(dict(a=shade), q)[0]) < .02; alt &= np.isin(k, [i for i, x in enumerate(names_) if x == "skin"])
    for w in ((1, -1, -1), (-1, -1, 1), (-1, 1, -1), (1, 1, 1)):
        w = np.array(w, F); x = q + w * e; dx = evaluate(piece, x)[0]
        if alt is not None and alt.any(): dx[alt] = evaluate(dict(a=shade), x[alt])[0]
        lap += dx
        for i, m in enumerate(names_):
            h = fig.HEIGHT.get(m); s = k == i
            if h is not None and s.any(): dx[s] -= h(x[s])
        g += w * dx[:, None]
    g /= np.linalg.norm(g, axis=1, keepdims=True) + 1e-9; bad = (g * N).sum(1) < .15; g[bad] = N[bad]
    # bend: + on edges, - in hollows (radius .01 = 1)
    r = .012 * getattr(fig, "AOR", 1); bend = np.zeros(len(q), F)
    for w in ((1, -1, -1), (-1, -1, 1), (-1, 1, -1), (1, 1, 1)): bend += evaluate(piece, q + np.array(w, F) * r)[0]
    bend = np.clip((bend - 4 * d) / (4 * r) , -1, 1); ao = np.zeros(len(q), F)
    for t, w in ((.02, .30), (.05, .28), (.11, .24), (.2, .18)): 
        t *= getattr(fig, "AOR", 1); a = evaluate(piece, q + g * t)[0]
        if hasattr(fig, "WORLD"): a = np.minimum(a, fig.WORLD(q + g * t))
        if alt is not None and alt.any(): a[alt] = np.maximum(a[alt], evaluate(dict(a=shade), q[alt] + g[alt] * t)[0])
        ao += w * np.clip((t - a) / t, 0, 1)
    ao = 1 - np.clip(ao, 0, 1); C = np.zeros((len(q), 3), F); R = np.zeros(len(q), F); M = np.zeros(len(q), F); A_ = np.full(len(q), -1, F)
    for i, m in enumerate(names_):
        s = k == i
        if s.any():
            C[s], R[s], M[s], *al = fig.PAINT[m](q[s], g[s], ao[s], bend[s])
            if al: A_[s] = al[0]                                                           # how much of the players colour is covered
    C = np.where((A_ < 0)[:, None], C * (.42 + .58 * ao)[:, None] * (1 + .22 * np.clip(bend, -1, 0))[:, None], C); A_ = np.abs(A_)
    B = np.cross(N, T) * S[:, None]; tn = np.stack([(g * T).sum(1), (g * B).sum(1), (g * N).sum(1)], 1); tn /= np.linalg.norm(tn, axis=1, keepdims=True) + 1e-9
    return n, C, R, M, tn, A_

if __name__ == "__main__":
    t0 = time.time()
    with Pool(4) as pool: got = pool.map(shape, names, 1)
    print({n: len(t) for n, v, t in got}, "all", sum(len(t) for n, v, t in got) + sum(len(t) for n, v, t in got if n in SAME.values()), round(time.time() - t0), "s", flush=True)
    V, T, P, uv, tan, sgn, nn = unwrap(got); Z = A.size * A.over; own = np.full((Z, Z), -1, np.int32); bary = np.zeros((Z, Z, 3), F)
    U = uv * Z - .5
    for i, t in enumerate(U):
        lo = np.maximum(np.floor(t.min(0)).astype(int) - 1, 0); hi = np.minimum(np.ceil(t.max(0)).astype(int) + 2, Z); det = (t[1, 1] - t[2, 1]) * (t[0, 0] - t[2, 0]) + (t[2, 0] - t[1, 0]) * (t[0, 1] - t[2, 1])
        if abs(det) < 1e-9: continue
        x, y = np.meshgrid(np.arange(lo[0], hi[0]), np.arange(lo[1], hi[1])); a = ((t[1, 1] - t[2, 1]) * (x - t[2, 0]) + (t[2, 0] - t[1, 0]) * (y - t[2, 1])) / det; b = ((t[2, 1] - t[0, 1]) * (x - t[2, 0]) + (t[0, 0] - t[2, 0]) * (y - t[2, 1])) / det; c = 1 - a - b
        s = (a >= -.001) & (b >= -.001) & (c >= -.001); own[y[s], x[s]] = i; bary[y[s], x[s]] = np.stack([a[s], b[s], c[s]], 1)
    Y, X = np.nonzero(own >= 0); I = own[Y, X]; W = bary[Y, X][:, :, None]; print("filled", round(len(I) / Z / Z, 2), flush=True)
    p = (V[T[I]] * W).sum(1); N = (nn[I] * W).sum(1); N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-9; Tn = (tan[I] * W).sum(1); S = sgn[I, 0]; pc = P[I]; jobs, idx = [], []
    for i, (n, *_) in enumerate(got):
        s = np.nonzero(pc == i)[0]
        for c in np.array_split(s, max(1, len(s) // 120000)):
            if len(c): jobs.append((n, p[c], N[c], Tn[c], S[c])); idx.append(c)
    AL = np.zeros(len(I), F); C, R, M, TN = np.zeros((len(I), 3), F), np.zeros(len(I), F), np.zeros(len(I), F), np.zeros((len(I), 3), F)
    with Pool(4) as pool:
        for c, (n, a, b, m, t, al) in zip(idx, pool.imap(paint, jobs, 1)): C[c], R[c], M[c], TN[c], AL[c] = a, b, m, t, al
    from scipy.ndimage import distance_transform_edt
    from PIL import Image
    near = distance_transform_edt(own < 0, return_distances=False, return_indices=True)
    def save(kind, val):
        im = np.zeros((Z, Z, val.shape[1]), F); im[Y, X] = val; im = im[near[0], near[1]]; im = im.reshape(A.size, A.over, A.size, A.over, -1).mean((1, 3))
        if kind == "Normal": im = im / (np.linalg.norm(im, axis=2, keepdims=True) + 1e-9) * .5 + .5; im *= 255
        im = np.clip(im[::-1] + .5, 0, 255).astype(np.uint8); Image.fromarray(im[:, :, 0] if im.shape[2] == 1 else im).save(f"{A.out}/{A.figure}_{kind}.png", optimize=True)
    save("Color", np.concatenate([C, AL[:, None] * 255], 1) if AL.min() < 1 else C); save("Roughness", R[:, None] * 255); save("Metalness", M[:, None] * 255); save("Normal", TN)
    out = {}; at = 0
    for i, (n, v, t) in enumerate(got): out[n + ".v"] = v; out[n + ".t"] = t; out[n + ".uv"] = np.zeros((len(t), 3, 2), F) if n in GLOW else uv[P == i]
    np.savez_compressed(f"{A.out}/{A.figure}.npz", **out); print("done", round(time.time() - t0), "s")
