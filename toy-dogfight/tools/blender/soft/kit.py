"""The soft kit: rounded boxes, drums and wedges that stand in for Roblox's Block, Cylinder and Wedge (src/shared/Soft.luau picks them).
   python3 tools/blender/soft/kit.py <folder for soft.glb>
Writes soft.glb (all meshes, turned half round like the jets, see menu/glb.py), tools/blender/soft/soft.json for the previews and
prints the lines for Config/Models. A class name is the share of each side (x, y, z) that is round: S, M or L. Every shape is a
polyhedron pulled in by an ellipsoid and swept with it, so flat faces stay flat and the shading runs smoothly round the edges."""
import json, math, os, sys, itertools
import numpy as np
import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
F = dict(S=.012, M=.045, L=.2)          # shares of a drum's length, and of a box; but
BAR, PLATE = .28, .4                    # L of a box that is round along two sides (a bar) or one (a board: its whole edge is a curve). Keep like Soft.luau
R = dict(M=.045, L=.17)                 # of a drum's diameter
W = dict(S=.02, M=.04, L=.10)           # of a wedge's height and depth
BOX = ["".join(c) for c in itertools.product("SML", repeat=3) if "L" in c or c == ("M",) * 3]
DRUM = ["LL", "LM", "ML", "SL", "MM", "LLF", "LMF", "LLS", "LMS"]   # F: finer, for big drums and close lenses; S: for small ones
BALL = dict(S=(10, 6), M=(14, 9))       # sides and rows: small balls, where Roblox's own is far too fine
WEDGE = ["LMM", "LLM", "LML", "LLL", "MLL", "MMM"]
SIDES = dict(LL=20, LM=24, MM=24, ML=16, SL=16, LLF=40, LMF=48, LLS=12, LMS=12)

def slerp(a, b, t):
    w = math.acos(max(-1, min(1, float(a @ b))))
    return a if w < 1e-6 else (math.sin((1 - t) * w) * a + math.sin(t * w) * b) / math.sin(w)

def round_solid(planes, corners, faces, f, n):
    """planes: (normal, offset); corners: the three planes that meet; faces: corners of each plane in order. f: radii, n: steps of an edge"""
    f = np.array(f, float); P = []
    for nn, d in planes:                                             # in a space where the ellipsoid is a unit ball
        q = np.array(nn, float) * f; l = np.linalg.norm(q); P.append((q / l, d / l - 1))
    V, N, T = [], [], []; edge = {}; at = {}
    def vert(c, d): V.append((c + d) * f); N.append(d / f / np.linalg.norm(d / f)); return len(V) - 1
    for ci, tri in enumerate(corners):
        a, b, c = [P[i][0] for i in tri]; o = np.linalg.solve(np.array([a, b, c]), np.array([P[i][1] for i in tri])); g = {}
        for i in range(n + 1):
            for j in range(n + 1 - i):
                k = n - i - j; e = slerp(b, c, j / (j + k)) if j + k else b; d = slerp(a, e, (j + k) / n); g[i, j] = vert(o, d / np.linalg.norm(d))
        for i in range(n):
            for j in range(n - i):
                T.append((g[i, j], g[i + 1, j], g[i, j + 1]))
                if i + j < n - 1: T.append((g[i + 1, j], g[i + 1, j + 1], g[i, j + 1]))
        A, B, C = tri; at[ci, A], at[ci, B], at[ci, C] = g[n, 0], g[0, 0], g[0, n]
        for (p, q), line in {(A, B): [g[n - s, 0] for s in range(n + 1)], (A, C): [g[n - s, s] for s in range(n + 1)], (B, C): [g[0, s] for s in range(n + 1)]}.items():
            edge.setdefault((min(p, q), max(p, q)), []).append(line if p < q else line[::-1])
    for (p, q), (x, y) in edge.items():
        for s in range(n): T += [(x[s], x[s + 1], y[s]), (x[s + 1], y[s + 1], y[s])]
    for fi, ring in enumerate(faces):
        for s in range(1, len(ring) - 1): T.append((at[ring[0], fi], at[ring[s], fi], at[ring[s + 1], fi]))
    return finish(V, N, T)

def finish(V, N, T):
    V, N = np.array(V, float), np.array(N, float); lo, hi = V.min(0), V.max(0); s = hi - lo; true, N0 = V, N; V = (V - (lo + hi) / 2) / s; N = N * s; N /= np.linalg.norm(N, axis=1)[:, None]; out = []
    for t in T:
        a, b, c = V[list(t)]; g = np.cross(b - a, c - a)
        if np.linalg.norm(g) < 1e-9: continue
        a, b, c = true[list(t)]; out.append(t if np.cross(b - a, c - a) @ N0[list(t)].sum(0) > 0 else t[::-1])  # which way is out: asked before a flat thing is blown up to a cube
    return V, N, np.array(out)

def box(name):
    l = {1: PLATE, 2: BAR}.get(name.count("L"), F["L"]); f = [l if c == "L" else F[c] for c in name]; n = {1: 1, 2: 2, 3: 3, 0: 2}[name.count("L")]
    planes = [((sx if a == 0 else 0, sx if a == 1 else 0, sx if a == 2 else 0), .5) for a in range(3) for sx in (-1, 1)]
    cs = [(x, 2 + y, 4 + z) for x in (0, 1) for y in (0, 1) for z in (0, 1)]; idx = {c: i for i, c in enumerate(cs)}
    fc = [[idx[(x, 2 + y, 4 + z)] for y, z in ((0, 0), (1, 0), (1, 1), (0, 1))] for x in (0, 1)] + [[idx[(x, 2 + y, 4 + z)] for x, z in ((0, 0), (1, 0), (1, 1), (0, 1))] for y in (0, 1)] + [[idx[(x, 2 + y, 4 + z)] for x, y in ((0, 0), (1, 0), (1, 1), (0, 1))] for z in (0, 1)]
    return round_solid(planes, cs, fc, f, n)

def wedge(name):
    f = [F["L"] if name[0] == "L" else F["M"], W[name[1]], W[name[2]]]; h = math.sqrt(.5)
    planes = [((-1, 0, 0), .5), ((1, 0, 0), .5), ((0, -1, 0), .5), ((0, 0, 1), .5), ((0, h, -h), 0)]     # the slope runs from the front edge below to the back edge above
    cs = [(x, p, q) for x in (0, 1) for p, q in ((2, 3), (2, 4), (3, 4))]
    return round_solid(planes, cs, [[0, 1, 2], [3, 4, 5], [0, 1, 4, 3], [0, 2, 5, 3], [1, 2, 5, 4]], f, 2 if name != "LLL" else 3)

def drum(name):
    fx, fr, k, n = F[name[0]], R[name[1]], SIDES[name], 1 if name in ("ML", "SL", "LLS", "LMS") else 2 + name.endswith("F"); V, N, T = [], [], []; rows = []
    for side in (-1, 1):
        for s in range(n + 1):
            a = math.pi / 2 * s / n; rows.append((side * (.5 - fx + fx * math.cos(a)), .5 - fr + fr * math.sin(a), side * math.cos(a) / fx, math.sin(a) / fr))
    rows = rows[:n + 1] + rows[n + 1:][::-1]
    for x, r, nx, nr in rows:
        for j in range(k):
            t = math.tau * (j + .5) / k; V.append((x, r * math.cos(t), r * math.sin(t))); q = np.array((nx, nr * math.cos(t), nr * math.sin(t))); N.append(q / np.linalg.norm(q))
    for i in range(len(rows) - 1):
        for j in range(k): a, b = i * k + j, i * k + (j + 1) % k; T += [(a, b, a + k), (b, b + k, a + k)]
    for i in (0, len(rows) - 1):
        for j in range(1, k - 1): T.append((i * k, i * k + j, i * k + j + 1))
    return finish(V, N, T)

def ball(name):
    k, m = BALL[name]; V, T = [(0, .5, 0)], []
    for j in range(1, m):
        a = math.pi * j / m
        for i in range(k): b = math.tau * (i + j % 2 / 2) / k; V.append((.5 * math.sin(a) * math.cos(b), .5 * math.cos(a), .5 * math.sin(a) * math.sin(b)))
    V.append((0, -.5, 0)); e = len(V) - 1
    for i in range(k): T += [(0, 1 + i, 1 + (i + 1) % k), (e, e - k + i, e - k + (i + 1) % k)]
    for j in range(m - 2):
        for i in range(k):
            a, b, c, d = 1 + j * k + i, 1 + j * k + (i + 1) % k, 1 + (j + 1) * k + i, 1 + (j + 1) * k + (i + 1) % k
            T += [(a, b, c), (b, d, c)] if j % 2 else [(a, b, d), (a, d, c)]          # rows are half a side apart
    return finish(V, [np.array(v) * 2 for v in V], T)

KIT = {**{f"soft_box_{c}": box(c) for c in BOX}, **{f"soft_drum_{c}": drum(c) for c in DRUM}, **{f"soft_wedge_{c}": wedge(c) for c in WEDGE}, **{f"soft_ball_{c}": ball(c) for c in BALL}}

def main(out):
    bpy.ops.wm.read_factory_settings(use_empty=True); os.makedirs(out, exist_ok=True)
    for name, (V, N, T) in KIT.items():
        turn = np.array([-1, 1, -1])                                 # half round about the upright: Studio turns a glb back
        q = V * turn * 4; m = bpy.data.meshes.new(name); m.from_pydata([(x, -z, y) for x, y, z in q], [], T.tolist()); m.validate(); m.polygons.foreach_set("use_smooth", [True] * len(m.polygons))
        uv = m.uv_layers.new(name="UVMap")                            # each side's own flat view, as Roblox lays its materials on a box
        for p in m.polygons:
            g = N[list(p.vertices)].sum(0); a = int(np.argmax(np.abs(g))); u, v = [(2, 1), (0, 2), (0, 1)][a]
            for li, vi in zip(p.loop_indices, p.vertices): uv.data[li].uv = (V[vi][u] + .5, V[vi][v] + .5)
        m.normals_split_custom_set_from_vertices([(x, -z, y) for x, y, z in N * turn]); m.update()
        o = bpy.data.objects.new(name, m); bpy.context.scene.collection.objects.link(o); o.select_set(True)
    path = os.path.join(out, "soft.glb"); bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_materials="NONE", export_animations=False)
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=path)
    for name, (V, N, T) in KIT.items():
        o = bpy.data.objects[name]; assert all(abs(d - 4) < 1e-3 for d in o.dimensions), (name, o.dimensions[:]); assert len(o.data.polygons) == len(T), name
    r = lambda a: [round(float(x), 4) for x in np.asarray(a).ravel()]
    json.dump({k: dict(p=r(V), n=r(N), i=T.ravel().tolist()) for k, (V, N, T) in KIT.items()}, open(os.path.join(HERE, "soft.json"), "w"), separators=(",", ":"))
    print(len(KIT), "meshes,", os.path.getsize(path) // 1024, "KB; triangles:", {k[5:]: len(T) for k, (V, N, T) in KIT.items()})

if __name__ == "__main__": main(sys.argv[1])
