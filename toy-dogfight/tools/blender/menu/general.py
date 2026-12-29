"""General Crumbs as he is in the game (Shared/GeneralModel, through ../models/dump.luau into MENU_WORK/general.json), with rounded
edges, chipped tin and a cut felt hat. For the Toy Storm poster and his portrait:  python3 general.py [samples] [scale]"""
from common import *
import json
Q = Matrix(((-1, 0, 0), (0, 0, 1), (0, 1, 0)))                    # Roblox (x, y, z), front -z -> here front -y, up z
def dump():
    p = work("general.json")
    if os.path.exists(p): return json.load(open(p))
    return next(j for j in json.load(open(work("planes.json"))) if j["job"].startswith("general"))["parts"]

def general(at=(0, 0, 0), scale=1.0, eyes=30):
    g = empty("general", at, scale=scale); s = lambda n, c, **k: painted(n, c, k.pop("under", (150, 140, 124)), scale=2.4, radius=.02, **k)
    felt = M("felt"); v = felt.coord(); n = felt.noise(v, 60, 6, .7); felt.set(col=felt.mix(felt.noise(v, 3, 5), srgb(20, 23, 30), srgb(50, 56, 70)), rough=.55, normal=felt.bump(n, .25, .004),)
    brass = steel("gbrass", (206, 154, 74), .24, (1, 1, 6)); brd = steel("gbrassd", (138, 98, 48), .36, (1, 1, 6))
    m = dict(Coat=s("coat", (32, 44, 62), rough=.42, chips=.25, coat=.3), CoatDark=s("coatd", (20, 25, 34), rough=.5, chips=.2), Lining=s("lin", (132, 26, 30), rough=.42, chips=.2, coat=.3), Tin=s("tin", (190, 164, 134), under=(92, 84, 76), rough=.34, chips=.45, coat=.5, metal=.15), TinDark=s("tind", (118, 92, 74), under=(70, 62, 56), rough=.4, chips=.4), Boot=s("boot", (22, 21, 24), rough=.3, chips=.2), Brass=brass, BrassDark=brd,
        Biscuit=s("bis", (190, 122, 58), under=(120, 72, 34), rough=.75, chips=.2), BiscuitDark=plain("bisd", (72, 38, 18), .8), Eye=glow("geye", (255, 120, 24), eyes), Socket=plain("sock", (8, 5, 5), .6), Hair=s("hair", (176, 172, 164), under=(110, 104, 98), rough=.4, chips=.2, coat=.3), HairDark=s("haird", (112, 108, 104), under=(70, 66, 62), rough=.45, chips=.2), Chip=plain("chip", (62, 56, 52), .4, .8), Rust=plain("rust", (112, 58, 30), .8), Ribbon=s("rib", (44, 78, 132), rough=.6, chips=.1), Glove=s("glove", (212, 204, 186), rough=.6, chips=.1), Tooth=plain("tooth", (216, 200, 160), .4))
    C = Q.to_4x4()
    for p in dump():
        c, sz, sl, sh = p["cf"], p["size"], p["slot"], p["shape"]; x, y, z = c[:3]
        hat = p["piece"] == "head" and y > 1.25 and sl in ("Boot", "Brass", "BrassDark", "CoatDark") or p["piece"] == "head" and sl == "Boot"
        if hat or p["piece"] == "key": continue
        if p["piece"] == "head" and sl.startswith("Biscuit"): z -= .17; y -= .20; k = .86; x *= k; y = 1.86 + (y - 1.86) * k; sz = [q * k for q in sz]
        if p["piece"] == "head" and abs(x) > 1.4: y += .22; x *= 1.10
        if sh == "Block": bpy.ops.mesh.primitive_cube_add(size=1)
        elif sh == "Ball": bpy.ops.mesh.primitive_uv_sphere_add(segments=40, ring_count=24, radius=.5)
        elif sh == "Cyl": bpy.ops.mesh.primitive_cylinder_add(vertices=48, radius=.5, depth=1, rotation=(0, math.pi / 2, 0)); bpy.ops.object.transform_apply(rotation=True, location=False, scale=False)
        else: h = .5; mesh("w", [(-h, -h, -h), (h, -h, -h), (h, -h, h), (-h, -h, h), (-h, h, h), (h, h, h)], [(0, 1, 2, 3), (3, 2, 5, 4), (0, 4, 5, 1), (0, 3, 4), (1, 5, 2)], False); bpy.context.view_layer.objects.active = bpy.context.scene.collection.objects[-1]
        o = bpy.context.view_layer.objects.active; o.data.transform(Matrix.Diagonal((*sz, 1))); r = Matrix(((c[3], c[4], c[5]), (c[6], c[7], c[8]), (c[9], c[10], c[11]))); o.parent = g; o.matrix_basis = Matrix.Translation(Q @ Vector((x, y, z))) @ (Q @ r).to_4x4(); o.data.materials.clear(); o.data.materials.append(m.get(sl, m["Coat"])); o.name = "g_" + sl
        if sh != "Ball": b = o.modifiers.new("b", "BEVEL"); b.width = min(sz) * (.16 if sh != "Cyl" else .12); b.segments = 3; b.limit_method = "ANGLE"
        o.data.shade_smooth(); o.data.set_sharp_from_angle(angle=math.radians(50)) if sh == "Ball" else None
        if sh != "Ball": w = o.modifiers.new("n", "WEIGHTED_NORMAL"); w.keep_sharp = True
    # the hat: two turned-up brims that meet in the points, the front one lower, with a brass cord; a low crown between them
    q = np.linspace(-1, 1, 81); W_ = 1.78
    def flap(y0, hi, dep, name):
        low = 1.24 + .16 * np.abs(q) ** 2.2; top = low + .10 + hi * (np.cos(q * math.pi / 2).clip(0)) ** .82 + .10 * np.abs(q) ** 6; R = []
        for i, t in enumerate(q):
            f = lambda u: (dep * (1 - abs(t) ** 2.0) * (1 + .16 * u)); zz = lambda u: low[i] + (top[i] - low[i]) * u; us = np.linspace(0, 1, 9); th = .035
            R.append([(t * W_, -f(u) - math.copysign(th, dep), zz(u)) for u in us] + [(t * W_, -f(u) + math.copysign(th, dep), zz(u)) for u in us[::-1]])
        mesh(name, *rings(np.array(R)), True, felt.m, g, sharp=50); tube("cord", [(t * W_, -dep * (1 - abs(t) ** 2) * 1.16, top[i] + .01) for i, t in enumerate(q)][::4], .036, brass, g); tube("cordl", [(t * W_, -dep * (1 - abs(t) ** 2) - math.copysign(.03, dep), low[i]) for i, t in enumerate(q)][::4], .028, brass, g)
    flap(0, .98, .50, "brimF"); flap(0, 1.16, -.62, "brimB")
    c = lathe("crown", [(0, .74), (.30, .70), (.50, .52), (.56, .2), (.57, 0)], (0, .05, 1.26), (0, 0, 0), 64, felt.m, g); c.scale = (1.15, .92, 1)
    for sx in (-1, 1): tube("loop", [(sx * .44, -.60, 1.36), (sx * .40, -.62, 1.52)], .03, brass, g)
    return g

def portrait(samples=40, scale=100):
    reset(); world((30, 36, 48), .25); general(eyes=2.2)
    back = M("back"); back.set(col=srgb(26, 32, 42), rough=.9); mesh("wall", [(-20, 5, -10), (20, 5, -10), (20, 5, 20), (-20, 5, 20)], [(0, 1, 2, 3)], False, back.m)
    light("AREA", (-3.2, -4.2, 3.4), (0, 0, .8), 420, (255, 214, 168), 1.8); light("AREA", (3.6, .6, 3.6), (0, 0, 1.4), 800, (120, 164, 255), 1.4); light("AREA", (-3.4, 1.6, 2.8), (0, 0, 1.6), 620, (255, 120, 50), 1.2); light("SPOT", (0, 1.4, -1), (0, 5, 1.4), 260, (255, 128, 56), 1, 90, 1); light("AREA", (1.2, -4.5, -.6), (0, 0, .8), 60, (255, 170, 110), 2)
    camera((-1.3, -7.2, .9), (0, 0, .98), 64, (0, -.4, 1), 4); render(work("general.png"), 768, 768, samples, scale, bounces=5)
if __name__ == "__main__": portrait(*(int(x) for x in sys.argv[1:3]))
