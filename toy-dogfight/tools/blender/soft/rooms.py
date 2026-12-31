"""Frames for tools/story/shots.mjs from the maps of tools/harness/dump_house.luau, and what a picture costs in triangles.
   python3 rooms.py <Map>=<dump.json> ... --out frames.json      then: node tools/story/shots.mjs frames.json <folder> <node_modules>"""
import json, math, os, sys
import numpy as np
KIT = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "soft.json")))
FURN = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../build/furniture")
BAKED = {k: g["t"] for d in os.environ.get("BAKED", FURN).split(":") if os.path.isdir(d) for f in os.listdir(d) if f.endswith(".json") for k, g in json.load(open(os.path.join(d, f))).items()}
TRI = dict(Block=12, Wedge=8, Cylinder=96, Ball=440, Egg=440, **{k: len(g["i"]) // 3 for k, g in KIT.items()}, **BAKED)   # Roblox's own round shapes: about
DAY = dict(sun=[.35, .49, .8], bright=2.2, ambient=[.44, .42, .40], outdoor=[.5, .5, .5], exposure=.1, tint=[1, .985, .955], contrast=.08, saturation=.08, bloom=.25)
NIGHT = dict(sun=[.3, .6, .74], bright=1.1, ambient=[.36, .40, .52], outdoor=[.3, .4, .6], exposure=.35, tint=[.97, .985, 1], contrast=.14, saturation=.04, bloom=.4)
VIEWS = dict(House=[("living", (76, 60, -8), (330, 44, 8), 66, DAY), ("sofa", (206, 58, -44), (226, 42, 30), 60, DAY), ("kitchen", (-190, 54, 58), (-206, 42, 8), 60, DAY), ("hearth", (306, 40, -28), (384, 30, 4), 60, DAY), ("books", (276, 60, -30), (330, 52, -118), 62, DAY), ("tv", (232, 52, -6), (222, 40, -100), 60, DAY), ("piano", (130, 44, -58), (66, 28, -88), 60, DAY), ("range", (-246, 56, -20), (-344, 52, 4), 66, DAY)],
             ToyStore=[("store", (62, 66, 146), (10, 46, -60), 66, NIGHT), ("aisle", (-194, 60, 60), (-200, 40, -80), 62, NIGHT), ("back", (46, 64, -156), (46, 40, -290), 66, NIGHT), ("claw", (-22, 62, 132), (-80, 42, 75), 60, NIGHT), ("railway", (122, 92, 30), (190, 66, -44), 62, NIGHT), ("tunnel", (172, 72, 40), (205, 52, -30), 62, NIGHT), ("keep", (84, 44, -176), (52, 42, -240), 64, NIGHT)],
             Bathroom=[("bath", (176, 112, 112), (-70, 50, -24), 62, DAY), ("basin", (120, 74, -78), (-126, 60, -60), 60, DAY), ("vanity", (40, 88, -62), (4, 72, -160), 66, DAY)],
             Museum=[("hall", (78, 30, 94), (8, 58, -30), 70, NIGHT), ("egypt", (312, 66, 84), (220, 36, -50), 64, NIGHT), ("shop", (348, 60, 62), (420, 40, -40), 64, NIGHT), ("stair", (44, 34, 20), (0, 30, -90), 66, NIGHT), ("mammoth", (-92, 36, 40), (-143, 28, 0), 60, NIGHT)])

def cost(parts, eye, at, fov, aspect=16 / 9):
    f = np.array(at, float) - eye; f /= np.linalg.norm(f); r = np.cross(f, (0, 1, 0)); r /= np.linalg.norm(r); u = np.cross(r, f); t = math.tan(math.radians(fov / 2)); n = soft = tri = 0
    for p in parts:
        if p["t"] >= .98: continue
        d = np.array(p["c"][:3]) - eye; h = np.linalg.norm(p["z"]) / 2; z = d @ f
        if z + h < .3 or abs(d @ r) > (z + h) * t * aspect + h * 1.3 or abs(d @ u) > (z + h) * t + h * 1.3: continue
        n += 1; soft += p["s"] in KIT; tri += TRI.get(p["s"], 100)
    return n, soft, tri

if __name__ == "__main__":
    out = sys.argv.pop(sys.argv.index("--out") + 1); sys.argv.remove("--out"); frames = []
    for a in sys.argv[1:]:
        m, path = a.split("="); parts = json.load(open(path))["parts"]
        print(m, "all of it:", len(parts), "parts,", sum(TRI.get(p["s"], 100) for p in parts if p["t"] < .98), "triangles")
        for name, eye, at, fov, mood in VIEWS[m]:
            frames.append(dict(name=f"{m}_{name}", file=path, eye=eye, at=at, fov=fov, roll=0, beams=[], skies=[], signs=[], mist=[], **mood)); print("  %s: %d parts in view, %d soft, %d triangles" % ((name,) + cost(parts, eye, at, fov)))
        lost = sorted({p["s"] for p in parts if p["s"] not in TRI})
        if lost: print("  NOT COUNTED, no geometry in $BAKED:", *lost)
    json.dump(frames, open(out, "w"))
