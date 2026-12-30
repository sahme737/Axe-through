"""General Rook as he is in the game: sculpted (../smooth), posed by Shared/GeneralModel through ../models/dump.luau. For the
Operation Midnight poster and his portrait:
  SMOOTH=1 lune run tools/blender/models/dump.luau $MENU_WORK/rook.json general:fist:bust ; SMOOTH_WORK=<build folder> bash run.sh general.py [samples] [scale]"""
from common import *
import json
Q = Matrix(((-1, 0, 0), (0, 0, 1), (0, 1, 0)))                    # Roblox (x, y, z), front -z -> here front -y, up z
def dump():
    return next(j for j in json.load(open(work("rook.json"))) if j["job"].startswith("general"))["parts"]

def general(at=(0, 0, 0), scale=1.0, eyes=30):
    """his sculpted meshes (../smooth/build.py, the folder in $SMOOTH_WORK) where the game puts them"""
    sys.path.append(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../smooth")); import figure
    src = os.environ["SMOOTH_WORK"]; Z = np.load(src + "/rook.npz"); g = empty("general", at, scale=scale)
    for i, p in enumerate(dump()):
        if not (p["key"] or "").startswith("rook_"): continue
        n = p["key"].split("_")[1]; v = Z[n + ".v"].astype(float); lo, hi = v.min(0), v.max(0); v = (v - (lo + hi) / 2) / np.maximum(hi - lo, 1e-6) * np.array(p["size"]); c = p["cf"]; r = Matrix(((c[3], c[4], c[5]), (c[6], c[7], c[8]), (c[9], c[10], c[11])))
        o = mesh(f"rook{i}", v.tolist(), Z[n + ".t"].tolist(), True, glow("geye", (255, 116, 10), eyes) if n == "eyes" else figure.material(src, "rook"))
        if n != "eyes": u = o.data.uv_layers.new(name="UVMap"); u.data.foreach_set("uv", Z[n + ".uv"].astype(np.float32).ravel())
        o.parent = g; o.matrix_basis = Matrix.Translation(Q @ Vector(c[:3])) @ (Q @ r).to_4x4()
    return g

def portrait(samples=40, scale=100):
    """From below, the fire behind him on one side, the other half of his face in the dark."""
    reset(); world((20, 26, 38), .12); general(eyes=1.0)
    back = M("back"); back.set(col=srgb(30, 28, 32), rough=.9); mesh("wall", [(-20, 5, -10), (20, 5, -10), (20, 5, 20), (-20, 5, 20)], [(0, 1, 2, 3)], False, back.m)
    light("AREA", (-3.9, -1.0, 1.35), (0, 0, .85), 470, (255, 186, 132), 1.0)                  # the fire, low at his side
    light("AREA", (-2.4, 2.4, 2.6), (0, 0, 1.2), 900, (255, 104, 34), .9); light("AREA", (2.3, 2.2, 2.5), (0, 0, 1.0), 640, (255, 120, 48), .6)   # rims
    light("AREA", (3.4, -3.4, 2.4), (0, 0, .8), 70, (120, 154, 220), 2)                      # just enough night to find the dark side
    light("SPOT", (-1.6, 2.0, -1), (-.6, 5, 1.0), 2600, (255, 92, 30), 1.4, 95, 1)
    camera((-.75, -6.6, -.95), (0, 0, .86), 104, (0, -.4, 1), 5.6); render(work("general.png"), 768, 768, samples, scale, bounces=5)
    import cv2                                                                                # his eyes glow a little into the dark
    im = cv2.imread(work("general.png")).astype(np.float32) / 255; b, _, r = cv2.split(im); h = im.shape[0]
    m = ((r > .8) & (r - b > .45)).astype(np.float32); m[:int(h * .36)] = 0; m[int(h * .46):] = 0; m = cv2.morphologyEx(m, cv2.MORPH_OPEN, np.ones((5, 5), np.uint8))
    g = sum(k * cv2.GaussianBlur(m, (0, 0), h * q) for k, q in ((.5, .012), (.9, .035))); im = 1 - (1 - im) * (1 - g[..., None].clip(0, .9) * np.array((.05, .42, 1), np.float32)); im += m[..., None] * np.array((.0, .10, .05), np.float32)
    cv2.imwrite(work("general.png"), (im.clip(0, 1) * 255).astype(np.uint8))
if __name__ == "__main__": portrait(*(int(x) for x in sys.argv[1:3]))
