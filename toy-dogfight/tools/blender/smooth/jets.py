"""The baked jets (upload/meshes/*.obj and their pictures) as .npz beside the sculpted planes, for scene.py and surface.py:
python3 jets.py <meshes dir> <textures dir>[:<newer dir>] <build dir>"""
import os, sys, numpy as np
src, tex, dst = sys.argv[1:]
for n in ("talon", "manta", "grizzly", "arrow"):
    for name in (n, n + "Menu"):
        V, T, F, cur = [], [], {}, None
        for line in open(f"{src}/{name}.obj"):
            k, *a = line.split() or [""]
            if k == "v": V.append([float(x) for x in a])
            elif k == "vt": T.append([float(x) for x in a[:2]])
            elif k == "o": cur = F.setdefault(a[0].split("_", 1)[1].replace("_", ":"), [])
            elif k == "f":
                c = [[int(x or 0) - 1 for x in q.split("/")] for q in a]
                for i in range(1, len(c) - 1): cur.append((c[0], c[i], c[i + 1]))
        V, T, out = np.array(V), np.array(T or [[0, 0]]), {}
        for q, f in F.items():
            f = np.array([[p[:2] for p in t] for t in f]); idx, inv = np.unique(f[..., 0], return_inverse=True); out[q + ".v"], out[q + ".t"], out[q + ".uv"] = V[idx], inv.reshape(-1, 3), T[f[..., 1]]
        np.savez(f"{dst}/{name}.npz", **out)
        for w in ("Color", "Normal", "Roughness", "Metalness"):
            p, to = [f"{d}/{n}_{w}.png" for d in reversed(tex.split(":")) if os.path.exists(f"{d}/{n}_{w}.png")][0], f"{dst}/{name}_{w}.png"
            if os.path.lexists(to): os.remove(to)
            os.symlink(p, to)
