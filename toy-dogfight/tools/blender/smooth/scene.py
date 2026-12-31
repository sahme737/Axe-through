"""Renders what the game builds (tools/harness/dump_smooth.luau) with the sculpted meshes of build.py in their places.
python3 scene.py dump.json <build dir> out.png [--turn 35] [--up 18] [--lens 60] [--w 1800] [--hh 560] [--samples 24] [--span 1]"""
import argparse, math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../menu"))
import json, numpy as np, bpy
from mathutils import Matrix
from common import *
import figure
import names as names_
ap = argparse.ArgumentParser(); ap.add_argument("dump"); ap.add_argument("dir"); ap.add_argument("out")
for k, v in dict(turn=35, up=18, lens=60, w=1800, hh=560, samples=24, span=1).items(): ap.add_argument("--" + k, type=type(v) if k != "span" else float, default=v)
A = ap.parse_args(); D = json.load(open(A.dump))["parts"]; reset(); Q = np.array(((1, 0, 0), (0, 0, -1), (0, 1, 0)), float)
GLOW = {f"{n}_{p}_{s}": c for n in ("rook",) for p, (s, c) in getattr(names_.load(n), "GLOW", {}).items()}; meshes, mats = {}, {}
def shape(key):
    if key in meshes: return meshes[key]
    name, piece, slot = key.split("_"); Z = np.load(f"{A.dir}/{name}.npz"); q = piece if piece + ".v" in Z else f"{piece}:{slot}"; v = Z[q + ".v"].astype(float); lo, hi = v.min(0), v.max(0); meshes[key] = (name, (v - (lo + hi) / 2) / np.maximum(hi - lo, 1e-6), Z[q + ".t"], Z[q + ".uv"]); return meshes[key]
def ball_(n=24, m=14):
    v = [(0, .5, 0)] + [(.5 * math.sin(math.pi * j / m) * math.cos(2 * math.pi * i / n), .5 * math.cos(math.pi * j / m), .5 * math.sin(math.pi * j / m) * math.sin(2 * math.pi * i / n)) for j in range(1, m) for i in range(n)] + [(0, -.5, 0)]; L = len(v) - 1
    f = [(0, 1 + (i + 1) % n, 1 + i) for i in range(n)] + [(L, L - n + i, L - n + (i + 1) % n) for i in range(n)] + [(1 + j * n + i, 1 + j * n + (i + 1) % n, 1 + (j + 1) * n + (i + 1) % n, 1 + (j + 1) * n + i) for j in range(m - 2) for i in range(n)]; return np.array(v), f, True
def cyl_(n=24):
    t = np.arange(n) * 2 * math.pi / n; r = np.stack([0 * t, np.cos(t) * .5, np.sin(t) * .5], 1); return np.concatenate([r - [.5, 0, 0], r + [.5, 0, 0]]), [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)] + [tuple(range(n))[::-1], tuple(range(n, 2 * n))], False
soft = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../soft/soft.json"))); cube = np.array([[x, y, z] for x in (-.5, .5) for y in (-.5, .5) for z in (-.5, .5)])
PRIM = dict(Block=(cube, [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)], False), Ball=ball_(), Egg=ball_(), Cylinder=cyl_(), Wedge=(np.array([[-.5, -.5, -.5], [.5, -.5, -.5], [-.5, -.5, .5], [.5, -.5, .5], [-.5, .5, .5], [.5, .5, .5]]), [(0, 1, 3, 2), (2, 3, 5, 4), (0, 4, 5, 1), (0, 2, 4), (1, 5, 3)], False))
PRIM.update({k: (np.array(g["p"]).reshape(-1, 3), np.array(g["i"]).reshape(-1, 3).tolist(), True) for k, g in soft.items()})
def mat(d):
    k = tuple(round(x * 255) for x in d["k"]); key = (k, d["m"], d["t"], d["r"])
    if key not in mats:
        metal = d["m"] == "Metal"; m = glow(str(key), k, 2.2) if d["m"] == "Neon" else plain(str(key), k, .35 if metal else max(.2, .6 - d["r"] * 1.4), .8 if metal else 0)
        if d["t"] > .02 and d["m"] != "Neon": b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"); b.inputs["Alpha"].default_value = 1 - d["t"]; b.inputs["Roughness"].default_value = .06
        mats[key] = m
    return mats[key]
pts = []
for i, d in enumerate(D):
    if d["t"] > .97: continue
    s, c = np.array(d["z"]), np.array(d["c"]); R = c[3:].reshape(3, 3)
    if d["s"] in PRIM: v, f, sm = PRIM[d["s"]]; o = mesh(f"p{i}", ((v * s) @ R.T + c[:3]) @ Q.T, f, sm, mat(d))
    elif "_" in d["s"]:
        n, v, f, uv = shape(d["s"]); tint = tuple(round(x * 255) for x in d["k"])
        o = mesh(f"p{i}", ((v * s) @ R.T + c[:3]) @ Q.T, f, True, glow("g" + d["s"], GLOW[d["s"]], 1.8) if d["s"] in GLOW else figure.material(A.dir, n, tint))
        if d["s"] not in GLOW: u = o.data.uv_layers.new(name="UVMap"); u.data.foreach_set("uv", uv.astype(np.float32).ravel())
    else: print("no shape", d["s"]); continue
    pts.append(np.array([q.co[:] for q in o.data.vertices]))
P = np.concatenate(pts); lo, hi = P.min(0), P.max(0); mid = (lo + hi) / 2; size = hi - lo; far = max(size[0] / A.w * A.hh * 1.0, size[2]) ; wide = max(size[0] * math.cos(math.radians(A.turn)) + size[1] * abs(math.sin(math.radians(A.turn))), size[2] * A.w / A.hh) * A.span
print("parts", len(D), "box", size.round(1)); k = wide * A.lens / 36; a, b = math.radians(A.turn), math.radians(A.up); u = wide / 60
eye = mid + k * np.array((-math.sin(a) * math.cos(b), math.cos(a) * math.cos(b), math.sin(b))); mesh("floor", [(-3000, -3000, lo[2] - .02), (3000, -3000, lo[2] - .02), (3000, 3000, lo[2] - .02), (-3000, 3000, lo[2] - .02)], [(0, 1, 2, 3)], mat=plain("fl", (96, 100, 108), .7)); world((170, 184, 206), .75)
light("AREA", tuple(mid + np.array((-20, 24, 30)) * u), tuple(mid), 15000 * u * u, (255, 240, 220), 16 * u); light("AREA", tuple(mid + np.array((30, 12, 10)) * u), tuple(mid), 4500 * u * u, (170, 200, 255), 16 * u); light("AREA", tuple(mid + np.array((0, -30, 22)) * u), tuple(mid), 9000 * u * u, (255, 226, 200), 16 * u)
camera(tuple(eye), tuple(mid), A.lens); render(A.out, A.w, A.hh, A.samples, threads=4)
