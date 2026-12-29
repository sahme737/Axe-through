"""The night workshop (scene_a.py) as files for Roblox: python3 workshop.py [picture size]
  meshes/workshop.obj: every thing once, standing at its own origin; textures/workshop_*.png: one sheet for all of them
  pictures/workshop_*: bench top, wall, window view, two blueprints; workshop.json: where every copy stands, camera and lights"""
from export import *
import export as X, props as P, scene_a as A
S = 1.1                                                                      # studs per unit
rob = lambda p: [round(float(c) * S, 3) for c in (p[0], p[2], -p[1])]
TURN = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0)))                            # here -> Roblox
KINDS = {                                                                    # name: (how to build one at the origin, triangles, part of the sheet)
    "lamp": (None, 5200, 1), "stand": (None, 1100, .7), "vice": (lambda z, r: P.vice(z, r), 2200, 1), "pot": (lambda z, r: P.brushes(z, 7), 2400, .8), "books": (lambda z, r: P.books(z, 7), 1100, .7), "spanner": (lambda z, r: P.spanner(z, r, 5, 1, "old"), 400, .8), "pliers": (lambda z, r: P.pliers(z, r), 800, .7),
    "hammer": (lambda z, r: P.hammer(z, r), 700, .7), "screwdriver": (lambda z, r: P.screwdriver(z, r, 4.4), 900, 1), "file": (lambda z, r: P.file_(z, r, 5), 600, .8), "caliper": (lambda z, r: P.caliper(z, r), 700, .8), "key": (lambda z, r: P.key(z, r), 900, 1), "coin": (lambda z, r: P.coin(z, r), 260, 1.8), "nut": (lambda z, r: P.nut(z, .2, "steel", r), 150, .8), "bolt": (lambda z, r: P.bolt(z, r, .13, 1.2), 800, .8), "sprue": (lambda z, r: P.sprue(z, r), 1300, .7)}
PIECE = dict(vice="vice", pot="brushes", pliers="pliers", hammer="hammers", caliper="caliper", screwdriver="screwdriver", file="spanner", sprue="sprue", bolt="bolts", nut="bolts", coin="coins", key="coins", books="shelf", lamp="lamp")      # the names HangarSet.luau uses; coins and shelf are new there
SPOTS = []                                                                    # (thing, matrix here, scale) of every copy
def cframe(m):
    SPOTS.append(m.copy())
    r = TURN @ m.to_3x3().normalized() @ TURN.transposed(); return rob(m.translation) + [round(r[i][j], 4) for i in range(3) for j in range(3)]

def record():
    """Runs scene_a without rendering and notes who stands where."""
    places = []
    def watch(name, fn, key):
        def f(at=(0, 0, 0), rot=(0, 0, 0), *a, **k):
            if not isinstance(rot, tuple): a = (rot, *a); r = (0, 0, 0)
            else: r = rot
            m = Matrix.Translation(at) @ Euler([math.radians(q) for q in r]).to_matrix().to_4x4(); size = key(a, k); places.append(dict(thing=name, cframe=cframe(m), **size)); return fn(at, *((rot,) if isinstance(rot, tuple) and rot_ok[name] else ()), *a, **k)
        return f
    rot_ok = dict(vice=1, pot=0, books=0, spanner=1, pliers=1, hammer=1, screwdriver=1, file=1, caliper=1, key=1, coin=1, nut=0, bolt=1, sprue=1, jar=0)
    k0 = lambda a, k: dict(scale=a[0] if a else 1.0); L = lambda base: lambda a, k: dict(scale=round((a[0] if a else base) / base, 3))
    one = lambda a, k: dict(scale=1.0)
    A.vice, A.brushes, A.pliers, A.hammer, A.caliper, A.key, A.sprue, A.coin = [watch(n, f, q) for n, f, q in (("vice", P.vice, k0), ("pot", P.brushes, one), ("pliers", P.pliers, k0), ("hammer", P.hammer, k0), ("caliper", P.caliper, k0), ("key", P.key, k0), ("sprue", P.sprue, k0), ("coin", P.coin, one))]
    A.spanner, A.screwdriver, A.file_, A.bolt = watch("spanner", P.spanner, L(5)), watch("screwdriver", P.screwdriver, L(4.4)), watch("file", P.file_, L(5)), watch("bolt", P.bolt, lambda a, k: dict(scale=round(a[1] / 1.2, 3), metal=a[2]))
    A.books = watch("books", P.books, lambda a, k: dict(scale=1.0, count=a[0]))
    oj = P.jar
    def jar(at, col, r=.75, h=1.5, *a, **k): places.append(dict(thing="jar", cframe=cframe(Matrix.Translation(at)), scale=1.0, color=list(col), radius=round(r * S, 3), height=round(h * S, 3))); return oj(at, col, r, h, *a, **k)
    A.jar = jar
    on = P.nut
    def nut(at, r=.28, m="steel", rot=(0, 0, 0)): places.append(dict(thing="nut", cframe=cframe(Matrix.Translation(at) @ Euler([math.radians(q) for q in rot]).to_matrix().to_4x4()), scale=round(r / .2, 3), metal=m)); return on(at, r, m, rot)
    A.nut = nut; A.render = lambda *a, **k: None; A.main(1, 10); return places

def sheet(name, plane, size, what="color"): pass

def flat(objs, name, centre, wide, high, face, px, light_=False):
    """Straight-on picture of flat things: only their colour, no light."""
    sc = bpy.context.scene; keep = {q for o in objs for q in [o, *o.children_recursive]}
    for o in bpy.data.objects: o.hide_render = o not in keep
    mats = {m for o in keep if o.type == "MESH" for m in o.data.materials if m}; em = [m for m in mats if not any(n.type == "BSDF_PRINCIPLED" and n.inputs["Emission Strength"].links for n in m.node_tree.nodes)]; back = emit(em, "color")
    c = bpy.data.cameras.new("flat"); c.type = "ORTHO"; c.ortho_scale = max(wide, high); o = bpy.data.objects.new("flat", c); sc.collection.objects.link(o); o.location = Vector(centre) + Vector(face) * 6; o.rotation_euler = (-Vector(face)).to_track_quat("-Z", "Y").to_euler(); sc.camera = o; bpy.context.view_layer.update()
    sc.render.resolution_x, sc.render.resolution_y = px, int(px * high / wide); sc.render.resolution_percentage = 100; sc.render.engine = "CYCLES"; sc.cycles.samples = 12; sc.cycles.use_denoising = False; sc.view_settings.view_transform = "Standard"; sc.view_settings.look = "None"; sc.view_settings.exposure = 0; sc.render.threads_mode = "FIXED"; sc.render.threads = 3; sc.world.node_tree.nodes["Background"].inputs[1].default_value = 0
    sc.render.image_settings.file_format = "PNG"; sc.render.image_settings.color_mode = "RGB"; sc.render.filepath = f"{X.OUT}/pictures/{name}.png"; bpy.ops.render.render(write_still=True); back(); bpy.data.objects.remove(o)

def main(size=2048, only_pictures=False):
    os.makedirs(X.OUT + "/pictures", exist_ok=True); places = record(); bpy.context.view_layer.update(); O = bpy.data.objects; by = lambda *n: [o for o in O if X.base(o) in n]
    lamp = [o for o in O if X.base(o) in ("a1", "a2", "jn", "lb", "shade", "inner")]; std = [o for o in by("sb", "ring", "ring2", "arm", "collar") if (Vector(o.matrix_world.translation) - Vector((-1.6, .9, 0))).length < 2 or X.base(o) == "arm"]
    # pictures of flat things first, while the scene stands
    flat(by("plank"), "workshop_bench", (1.0, -.1, 0), 44, 30, (0, 0, 1), 2048); flat(by("wall"), "workshop_wall", (4, 15.8, 14), 56, 28, (0, -1, 0), 2048); flat(by("city"), "workshop_window", (-13, 15.6, 14.5), 19, 18, (0, -1, 0), 1024)
    w = X.OUT + "/pictures/workshop_window.png"; im = Image.open(w).convert("RGB"); from PIL import ImageFilter; im.filter(ImageFilter.GaussianBlur(9)).point(lambda v: int(v * .9)).save(w, optimize=True)                       # out of focus, as through the lens
    for o in O: o.hide_render = False
    for a, b in (("bp1", "workshop_blueprint_talon"), ("bp2", "workshop_blueprint_manta")): Image.open(work(a + ".png")).convert("RGB").resize((1024, 717), Image.LANCZOS).save(f"{X.OUT}/pictures/{b}.png", optimize=True)
    if only_pictures: return places
    s = Spec(); s.high, s.low, s.small = {}, {}, {}; W = (-9.6, 12.9, 0)
    arms = sorted(by("arm"), key=lambda o: sum(p.co.x for p in o.data.splines[0].points)); std = [o for o in std if X.base(o) != "arm"] + [arms[0]]
    G = {"lamp": ([X.solid(o) for o in lamp], W), "stand": ([X.solid(o) for o in std], (-1.6, .9, 0))}; old = set(O) - {o for g, _ in G.values() for o in g}
    for o in old: O.remove(o)
    for n, (b, tri, k) in KINDS.items():
        if b:
            P.R.seed(11); had = set(O); b((0, 0, 0), (0, 0, 0)); bpy.context.view_layer.update(); new = [o for o in O if o not in had]; hs = [X.solid(o) for o in new if o.type in ("MESH", "CURVE")]; at = (0, 0, 0)
            for o in new: O.remove(o)
        else: hs, at = G[n]
        h = join(hs, "H_" + n); h.data.transform(Matrix.Translation(-Vector(at))); s.high[n] = h; s.low[f"{n}_Baked"] = (n, tri, 0, None); s.small[f"{n}_Baked"] = k
    s.to = lambda p: (p[0] * S, p[2] * S, -p[1] * S); s.axes = True; X.workshop_spec = s
    lows = {}
    for i, (n, h) in enumerate(s.high.items()):                               # far apart, so that no ray meets a neighbour
        h.location = (i * 40, 0, 0); l = decimate(copy(h, "L_" + n), KINDS[n][1]); lows[n + "_Baked"] = l; l.data.shade_smooth(); l.data.set_sharp_from_angle(angle=math.radians(48))
        while l.data.uv_layers: l.data.uv_layers.remove(l.data.uv_layers[0])
        l.data.uv_layers.new(name="UV")
    bpy.context.view_layer.update(); X.unwrap(s, lows); img = X.bake(s, lows, size); X.pictures("workshop", img, lows, size); units = lambda p: (p[0], p[2], -p[1])
    pieces = {}
    for q, m in list(zip(places, SPOTS)) + [(dict(thing="lamp", scale=1.0), Matrix.Translation(W))]:
        if q["thing"] == "jar": continue
        n = PIECE.get(q["thing"]) or ("spanners" if m.translation.z > 5 else "spanner"); c = copy(lows[q["thing"] + "_Baked"], "c"); c.matrix_world = Matrix.Identity(4); c.data.transform(m @ Matrix.Scale(q["scale"], 4)); pieces.setdefault(n, []).append(c)
    out = {n + "_Baked": join(v, "P_" + n) for n, v in pieces.items()}
    def slab(name, size_, at, turn=0, stand_=False, uv=(0, 0, 1, 1)):          # a flat picture as a thin sheet
        w, h = size_[0] / 2, size_[1] / 2; e = .08; Q = ((-w, -h), (w, -h), (w, h), (-w, h)); v = [(x, y, 0) for x, y in Q] + [(x, y, -e) for x, y in Q] if not stand_ else [(x, 0, y) for x, y in Q] + [(x, e, y) for x, y in Q]
        o = mesh(name, v, [(0, 1, 2, 3), (7, 6, 5, 4)] + [(i, i + 4, (i + 1) % 4 + 4, (i + 1) % 4) for i in range(4)], False); o.data.transform(Matrix.Translation(at) @ Matrix.Rotation(math.radians(turn), 4, "Z")); l = o.data.uv_layers.new(name="UV"); C = ((uv[0], uv[1]), (uv[2], uv[1]), (uv[2], uv[3]), (uv[0], uv[3]))
        for d, x in zip(l.data, o.data.loops): d.uv = C[x.vertex_index % 4]
        return o
    out["bench_Wood"] = slab("bench", (44, 30), (1, -.1, 0)); out["wall_Peg"] = slab("wall", (56, 28), (4, 15.8, 14), stand_=True); out["window_View"] = slab("view", (19, 18), (-13, 15.6, 14.5), stand_=True)
    out["plans_PrintA"] = slab("pa", (14, 9.8), (-3.6, -1.6, .05), -17); out["plans_PrintB"] = slab("pb", (12, 8.4), (11.5, 4.4, .07), 14)
    parts = [box("f", (.7, .9, 18), (-13 + x, 15.35, 14.5), bevel=.08) for x in (-9.4, -3.1, 3.1, 9.4)] + [box("f", (19.5, .95, .7), (-13, 15.35, z), bevel=.08) for z in (5.7, 14, 23.3)] + [box("f", (21, 2.4, .5), (-13, 15.0, 5.1), bevel=.1)]; bpy.context.view_layer.update()
    f = join([X.solid(o) for o in parts], "frame"); f.data.uv_layers.new(name="UV") if not f.data.uv_layers else None; out["window_Frame"] = f
    sh = [box("s", (30, 3.2, .5), (13, 14.3, 15.4), bevel=.06), box("s", (90, .5, 2.2), (0, 15.4, 1.1), bevel=.08)]; bpy.context.view_layer.update()
    for o, n in zip(sh, ("shelf_WalnutB", "bench_WalnutB")): q = X.solid(o); q.data.uv_layers.new(name="UV") if not q.data.uv_layers else None; out[n] = q
    info = X.write(f"{X.OUT}/meshes/workshop.obj", "workshop", out, units)
    st = copy(lows["stand_Baked"], "st"); st.matrix_world = Matrix.Identity(4); st.data.transform(Matrix.Translation((-1.76 / S, .99 / S, 0))); info2 = X.write(f"{X.OUT}/meshes/stand.obj", "stand", {"stand_Baked": st}, s.to)
    for q in places:
        if q["thing"] == "jar": q["note"] = "from parts: glass does not bake"
    json.dump(dict(workshop=info, stand=info2), open(work("workshop.json"), "w")); json.dump(places, open(work("places.json"), "w")); print({k: (q["tris"], q["size"]) for k, q in {**info, **info2}.items()})
if __name__ == "__main__": main(int(sys.argv[1]) if len(sys.argv) > 1 else 2048)
