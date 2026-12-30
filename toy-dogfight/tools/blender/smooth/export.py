"""The built figures and planes (build.py) as files for upload:  python3 export.py <build dir> <upload dir> rook maddox ...
Writes <upload>/models/<name>.glb (turned half round, as tools/blender/menu/glb.py does: Studio turns it back), <upload>/textures/<name>_<map>.png
and <upload>/MODELS.txt for tools/paste_ids.py --slots. One object per joint; its name is its key in Config/Models."""
import os, shutil, sys
import numpy as np, bpy
from mathutils import Matrix
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import names as names_; src, dst, *names = sys.argv[1:]
os.makedirs(dst + "/models", exist_ok=True); os.makedirs(dst + "/textures", exist_ok=True); v3 = lambda q: "v3(" + ", ".join(f"{x:g}" for x in q) + ")"; ids, rows = [], []
for name in names:
    fig = names_.load(name); Z = np.load(f"{src}/{name}.npz"); glow = getattr(fig, "GLOW", {}); bpy.ops.wm.read_factory_settings(use_empty=True); boxes = {}; tris = 0
    for n in fig.PIECES:
        if n + ".v" not in Z: continue
        n, _, sl = n.partition(":"); q = n + (":" + sl if sl else "")
        v, t = Z[q + ".v"].astype(float), Z[q + ".t"]; slot = glow[n][0] if n in glow else getattr(fig, "SLOT", {}).get(n, sl or "Baked"); key = f"{name}_{n}_{slot}"; at = getattr(fig, "PLACE", {}).get(n, (0, 0, 0)); v = v / getattr(fig, "SCALE", {}).get(n, 1) + np.array(at)
        m = bpy.data.meshes.new(key); m.from_pydata([(-x, z, y) for x, y, z in v.tolist()], [], t.tolist()); m.shade_smooth()   # Roblox -> Blender (x, -z, y), then half round
        if n not in glow: u = m.uv_layers.new(name="UVMap"); u.data.foreach_set("uv", Z[q + ".uv"].astype(np.float32).ravel())
        o = bpy.data.objects.new(key, m); bpy.context.scene.collection.objects.link(o); lo, hi = v.min(0), v.max(0); boxes[key] = [round(float(x), 4) for x in hi - lo], [round(float(x), 4) for x in (lo + hi) / 2]; tris += len(t)
        size = [max(x, .05) for x in boxes[key][0]]; spin = getattr(fig, "SPIN", {}).get(n); extra = f", spin = {v3(spin[0])}, axis = {v3(spin[1])}" if spin else ""
        ids.append(f'\t{key} = "",'); rows.append(f'\t{key} = {{ set = "{name}", piece = "{n}", slot = "{slot}", size = {v3(size)}, center = {v3(boxes[key][1])}{extra} }},')
    path = f"{dst}/models/{name}.glb"; bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_materials="NONE", export_animations=False)
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=path); got = {o.name: o for o in bpy.data.objects if o.type == "MESH"}; assert got.keys() == boxes.keys()
    for k, o in got.items():                                                               # after Studios half turn it must stand as the game expects
        p = np.array([(o.matrix_world @ q.co)[:] for q in o.data.vertices]); p = np.stack([-p[:, 0], p[:, 2], p[:, 1]], 1); assert np.allclose((p.min(0) + p.max(0)) / 2, boxes[k][1], atol=.002) and np.allclose(np.ptp(p, axis=0), boxes[k][0], atol=.002), k
    if os.path.exists(f"{src}/{name}_Color.png"):
        for w in ("Color", "Normal", "Roughness", "Metalness"): shutil.copy(f"{src}/{name}_{w}.png", f"{dst}/textures/")
    print("OK", name, len(boxes), "meshes,", tris, "triangles,", os.path.getsize(path) // 1024, "KB")
open(dst + "/MODELS.txt", "w").write("-- Lines for src/shared/Config/Models.luau (tools/paste_ids.py --slots puts them there)\n-- into Ids\n" + "\n".join(ids) + "\n\n-- into Meshes\n" + "\n".join(rows) + "\n")
