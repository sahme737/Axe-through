"""General Rook as he is in the game (Shared/GeneralModel, through ../models/dump.luau), with rounded edges and worn paint. For the
Operation Midnight poster and his portrait:
  lune run tools/blender/models/dump.luau $MENU_WORK/rook.json general:fist:bust ; bash run.sh general.py [samples] [scale]"""
from common import *
import json
Q = Matrix(((-1, 0, 0), (0, 0, 1), (0, 1, 0)))                    # Roblox (x, y, z), front -z -> here front -y, up z
def dump():
    return next(j for j in json.load(open(work("rook.json"))) if j["job"].startswith("general"))["parts"]

def general(at=(0, 0, 0), scale=1.0, eyes=30):
    g = empty("general", at, scale=scale); s = lambda n, c, **k: painted(n, c, k.pop("under", (120, 116, 110)), scale=2.4, radius=.014, **k)
    cloth = lambda n, c: s(n, c, under=(96, 96, 100), rough=.5, chips=.22, coat=.18)
    m = dict(Coat=cloth("coat", (40, 45, 54)), CoatDark=cloth("coatd", (26, 29, 36)), Lining=s("lin", (112, 26, 24), rough=.5, chips=.12), Tin=s("tin", (150, 134, 118), under=(74, 66, 60), rough=.4, chips=.3, coat=.3), TinDark=s("tind", (92, 78, 68), under=(56, 50, 46), rough=.5, chips=.2),
        Hair=s("hair", (66, 66, 70), rough=.5, chips=.15), Steel=steel("steel", (104, 108, 118), .3, (1, 1, 6)), SteelDark=steel("steeld", (58, 61, 69), .36, (1, 1, 6)), Boot=s("boot", (17, 17, 20), rough=.28, chips=.2, coat=.4), Glove=s("glove", (19, 18, 21), rough=.42, chips=.08),
        Rook=s("rook", (236, 142, 14), under=(120, 72, 34), rough=.4, chips=.2), Chip=plain("chip", (44, 38, 36), .5, .6), Eye=glow("geye", (255, 104, 0), eyes), Socket=plain("sock", (6, 4, 5), .7))
    for p in dump():
        c, sz, sl, sh = p["cf"], p["size"], p["slot"], p["shape"]; x, y, z = c[:3]
        if p["piece"] == "key" or sl not in m: continue
        if sh == "Block": bpy.ops.mesh.primitive_cube_add(size=1)
        elif sh == "Ball": bpy.ops.mesh.primitive_uv_sphere_add(segments=40, ring_count=24, radius=.5)
        elif sh == "Cyl": bpy.ops.mesh.primitive_cylinder_add(vertices=64, radius=.5, depth=1, rotation=(0, math.pi / 2, 0)); bpy.ops.object.transform_apply(rotation=True, location=False, scale=False)
        else: h = .5; mesh("w", [(-h, -h, -h), (h, -h, -h), (h, -h, h), (-h, -h, h), (-h, h, h), (h, h, h)], [(0, 1, 2, 3), (3, 2, 5, 4), (0, 4, 5, 1), (0, 3, 4), (1, 5, 2)], False); bpy.context.view_layer.objects.active = bpy.context.scene.collection.objects[-1]
        o = bpy.context.view_layer.objects.active; o.data.transform(Matrix.Diagonal((*sz, 1))); r = Matrix(((c[3], c[4], c[5]), (c[6], c[7], c[8]), (c[9], c[10], c[11]))); o.parent = g; o.matrix_basis = Matrix.Translation(Q @ Vector((x, y, z))) @ (Q @ r).to_4x4(); o.data.materials.clear(); o.data.materials.append(m[sl]); o.name = "g_" + sl
        if sh != "Ball": b = o.modifiers.new("b", "BEVEL"); b.width = min(.035, min(sz) * .22); b.segments = 3; b.limit_method = "ANGLE"
        o.data.shade_smooth()
        if sh != "Ball": w = o.modifiers.new("n", "WEIGHTED_NORMAL"); w.keep_sharp = True
    return g

def portrait(samples=40, scale=100):
    """From below, the fire behind him on one side, the other half of his face in the dark."""
    reset(); world((20, 26, 38), .12); general(eyes=1.0)
    back = M("back"); back.set(col=srgb(30, 28, 32), rough=.9); mesh("wall", [(-20, 5, -10), (20, 5, -10), (20, 5, 20), (-20, 5, 20)], [(0, 1, 2, 3)], False, back.m)
    light("AREA", (-3.9, -1.0, 1.35), (0, 0, .85), 820, (255, 186, 132), 1.0)                  # the fire, low at his side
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
