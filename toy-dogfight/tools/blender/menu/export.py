"""Makes the Roblox versions of a plane: cuts the big model down, splits it by kit piece and colour slot, unwraps it once, bakes
the panel lines, wear and stencils into four pictures, and writes a menu and a flying version that share those pictures.
  python3 export.py talon|manta|arrow|grizzly [picture size]      -> $OUT/meshes/*.obj, $OUT/textures/*.png, $OUT/<plane>.json
Names are <set>_<piece>_<slot> as in Config/Models.luau. Units are studs, -Z is forward, +Y up, like the other sets."""
from common import *
import json, re, time
from PIL import Image
OUT = os.environ.get("OUT", "/mnt/project-files/ToyDogfight/upload")
base = lambda o: o.name.split(".")[0]
GEAR = ("tyre", "hub", "nl", "no", "fork", "tine", "brace", "lampb", "lamp", "nd", "ml", "mo", "axle", "mb", "hose", "md")

def tris(o): o.data.calc_loop_triangles(); return len(o.data.loop_triangles)
def solid(o):
    """evaluated copy with its transform in the points, materials kept"""
    dg = bpy.context.evaluated_depsgraph_get(); m = bpy.data.meshes.new_from_object(o.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg); m.transform(o.matrix_world)
    if o.matrix_world.determinant() < 0: m.flip_normals()
    if not m.materials: [m.materials.append(x.material) for x in o.material_slots]
    n = bpy.data.objects.new(o.name, m); bpy.context.scene.collection.objects.link(n); return n
def only(objs, active=None):
    bpy.ops.object.select_all(action="DESELECT"); [o.select_set(True) for o in objs]; bpy.context.view_layer.objects.active = active or objs[0]
def outward(o):
    """Turns every connected piece right side out: Roblox does not draw faces from behind, and the bake ignores them."""
    import bmesh
    b = bmesh.new(); b.from_mesh(o.data)
    if len(b.faces) < 60000: bmesh.ops.recalc_face_normals(b, faces=b.faces[:])
    b.faces.ensure_lookup_table(); seen = set(); b.normal_update()
    for f0 in b.faces:
        if f0.index in seen: continue
        seen.add(f0.index); part, todo = [f0], [f0]
        while todo:
            for e in todo.pop().edges:
                for g in e.link_faces:
                    if g.index not in seen: seen.add(g.index); part.append(g); todo.append(g)
        c = sum((f.calc_center_median() for f in part), Vector()) / len(part); area = sum(f.calc_area() for f in part); vol = sum((f.calc_center_median() - c).dot(f.normal) * f.calc_area() for f in part)
        if vol < -1e-3 * area ** 1.5: bmesh.ops.reverse_faces(b, faces=part)
        elif abs(vol) <= 1e-3 * area ** 1.5 and sum(f.normal.z * f.calc_area() for f in part) < 0: bmesh.ops.reverse_faces(b, faces=part)       # a flat sheet looks up
    if base(o) in ("throat", "duct", "inner"): bmesh.ops.reverse_faces(b, faces=b.faces[:])                       # seen from within
    if base(o) == "tub": d = bmesh.ops.duplicate(b, geom=b.verts[:] + b.edges[:] + b.faces[:]); bmesh.ops.reverse_faces(b, faces=[q for q in d["geom"] if isinstance(q, bmesh.types.BMFace)])                 # both sides show
    b.to_mesh(o.data); b.free()
def join(objs, name):
    if name.startswith("H_"): [outward(o) for o in objs]
    if len(objs) > 1: only(objs); bpy.ops.object.join()
    objs[0].name = name; return objs[0]
def decimate(o, target):
    n = tris(o)
    if n > target: m = o.modifiers.new("d", "DECIMATE"); m.ratio = target / n; m.use_collapse_triangulate = True; bpyapply(o)
    return o
def cut(o, keep):
    """keep: list of (point, normal): what lies on the normal's side of every plane stays"""
    import bmesh
    for p, n in keep:
        b = bmesh.new(); b.from_mesh(o.data); bmesh.ops.bisect_plane(b, geom=b.verts[:] + b.edges[:] + b.faces[:], plane_co=p, plane_no=n, clear_inner=True, dist=1e-5); b.to_mesh(o.data); b.free()
    return o
def copy(o, name): c = o.copy(); c.data = o.data.copy(); c.name = name; bpy.context.scene.collection.objects.link(c); return c

# ---- the planes: which part of the big model goes where ------------------------------------------------------
class Spec: pass
def talon():
    from jet import jet; import jet as J
    old = J.skin; J.skin = lambda n, *a, **k: old(n, "jetgame", metal=.12)
    r = jet(gear=True, burn=0, missiles=True); bpy.context.view_layer.update(); A = [o for o in bpy.data.objects if o.type in ("MESH", "CURVE")]
    g = lambda *n: [solid(o) for o in A if base(o) in n]
    H = dict(hull=g("body"), wing=g("wing"), tail=g("stab", "fin", "pod"), nozzle=g("petal", "nring", "throat", "core"), cockpit=g("bow", "sill", "tub", "dash", "seat", "head", "torso", "Sphere", "mask", "ant", "pitot"), canopy=g("canopy"), arms=g("pylon", "rail", "tip", "bod", "band", "mf"), gear=g(*GEAR))
    s = Spec(); s.high = {k: join(v, "H_" + k) for k, v in H.items()}; Y = 2.09; P = []
    for q in (-1, 1):                                                                              # nozzles as plain turned shapes, the petals come from the picture
        o = lathe("low", [(.01, 8.80), (.33, 8.80), (.40, 8.82), (.398, 8.93), (.379, 8.98), (.379, 9.15), (.346, 9.45), (.286, 9.80), (.268, 9.80), (.32, 9.45), (.33, 8.98), (.01, 8.96)], (0, .57 * q, 0), (0, 90, 0), 28, closed=True); bpy.context.view_layer.update(); P.append(solid(o)); bpy.data.objects.remove(o)
    s.proxy = {"nozzle": join(P, "H_low")}
    # slot: (big model, triangles in the menu, in flight (0 = not there), cuts)
    s.low = {"fuselage_Paint": ("hull", 5000, 1950, [[((.68, 0, 0), (-1, 0, 0))], [((.84, 0, 0), (1, 0, 0))]]), "fuselage_Team": ("hull", 5000, 0, [[((.68, 0, 0), (1, 0, 0)), ((.84, 0, 0), (-1, 0, 0))]]),
        "wingL_Paint": ("wing", 2600, 210, [[((0, -Y, 0), (0, 1, 0)), ((0, 0, 0), (0, -1, 0))]]), "wingL_Team": ("wing", 2600, 210, [[((0, -Y, 0), (0, -1, 0))]]), "wingR_Paint": ("wing", 2600, 210, [[((0, Y, 0), (0, -1, 0)), ((0, 0, 0), (0, 1, 0))]]), "wingR_Team": ("wing", 2600, 210, [[((0, Y, 0), (0, 1, 0))]]),
        "tail_Team": ("tail", 2200, 620, None), "engine_Steel": ("nozzle", 1900, 700, None), "cockpit_Dark": ("cockpit", 2200, 0, None), "cockpit_Canopy": ("canopy", 420, 0, None), "wheels_Shell": ("arms", 2400, 760, None), "wheels_Rubber": ("gear", 2600, 0, None)}
    s.to = lambda p: (p[1] * 1.23, p[2] * 1.15, (p[0] - 5.62) * 1.03); s.small = {"wheels_Rubber": .5, "wheels_Shell": .6, "cockpit_Dark": .7, "cockpit_Canopy": .02}
    s.flyteam = True; return s

def manta():
    from nightmanta import manta as build; import nightmanta as J, jet as K
    old = K.skin; J.skin = lambda n, b, *a, **k: old(n, "mantagame", *a, **{**k, "metal": .10})
    r = build(gear=True, eng=1.41); bpy.context.view_layer.update(); A = [o for o in bpy.data.objects if o.type in ("MESH", "CURVE")]; g = lambda *n: [solid(o) for o in A if base(o) in n]
    H = dict(body=g("manta"), glass=g("pane"), engine=g("intake", "lip", "exh"), gear=g("tyre", "hub", "ml", "md")); s = Spec(); s.high = {k: join(v, "H_" + k) for k, v in H.items()}
    W = 1.95; lead = Vector((.55, .78, 0)).normalized()                                           # along the leading edge outward: s grows .77 per unit of y
    s.low = {"fuselage_Stealth": ("body", 5600, 1500, [[((0, W, 0), (0, -1, 0)), ((0, -W, 0), (0, 1, 0))]])}
    for side, n in ((-1, "wingL"), (1, "wingR")):
        inn = ((0, side * W, 0), (0, side, 0)); tip = 5.25; nl = Vector((.79, -side * .61, 0)).normalized(); p = (.22 + (1.95 - .55) * .7707 + .30, side * W, 0)
        s.low[n + "_Stealth"] = ("body", 5600, 900, [[inn, (p, nl), ((0, side * tip, 0), (0, -side, 0))]])
        s.low[n + "_Team"] = ("body", 5600, 500, [[inn, (p, -nl), ((0, side * tip, 0), (0, -side, 0))], [((0, side * tip, 0), (0, side, 0))]])
    s.low.update({"cockpit_Dark": ("glass", 700, 200, None), "engine_Burnt": ("engine", 700, 420, None), "wheels_Rubber": ("gear", 2600, 0, None)})
    s.to = lambda p: (p[1] * 1.025, p[2] * 1.15, (p[0] - 2.6) * 1.13); s.small = {"wheels_Rubber": .45}; s.flyteam = True; return s
try:
    from warbirds import arrow, grizzly
except ImportError: pass

# ---- pictures -------------------------------------------------------------------------------------------------
def emit(mats, what):
    """Makes every material shine with one of its own inputs, so a plain light bake records it."""
    undo = []
    for m in mats:
        t = m.node_tree; b = next((n for n in t.nodes if n.type == "BSDF_PRINCIPLED"), None); out = next(n for n in t.nodes if n.type == "OUTPUT_MATERIAL"); e = t.nodes.new("ShaderNodeEmission"); old = out.inputs[0].links[0].from_socket if out.inputs[0].links else None; made = [e]
        def feed(sock, to):
            if sock.links: t.links.new(sock.links[0].from_socket, to)
            else: to.default_value = sock.default_value
        if b is None: e.inputs[0].default_value = (.02, .02, .02, 1)
        elif what == "color": feed(b.inputs["Base Color"], e.inputs[0])
        else:
            c = t.nodes.new("ShaderNodeCombineColor"); made.append(c); feed(b.inputs["Roughness"], c.inputs[0]); feed(b.inputs["Metallic"], c.inputs[1]); t.links.new(c.outputs[0], e.inputs[0])
        t.links.new(e.outputs[0], out.inputs[0]); undo.append((t, out, old, made))
    def back():
        for t, out, old, made in undo:
            if old: t.links.new(old, out.inputs[0])
            [t.nodes.remove(n) for n in made]
    return back

def bake(s, lows, size):
    sc = bpy.context.scene; sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.render.threads_mode = "FIXED"; sc.render.threads = 3; img = {}
    mat = bpy.data.materials.new("atlas"); mat.use_nodes = True; tex = mat.node_tree.nodes.new("ShaderNodeTexImage"); mat.node_tree.nodes.active = tex
    for o in lows.values(): o.data.materials.clear(); o.data.materials.append(mat)
    for what in ("color", "rm", "normal"):
        im = bpy.data.images.new(what, size, size, float_buffer=True, alpha=True); im.generated_color = (0, 0, 0, 0) if what != "normal" else (.5, .5, 1, 0); im.colorspace_settings.name = "Non-Color"; tex.image = im; sc.cycles.samples = 5 if what != "normal" else 8
        for k, o in lows.items():
            h = s.high[s.low[k][0]]
            if s.low[k][0] == "canopy": continue
            t0 = time.time(); back = emit([m for m in h.data.materials if m], what) if what != "normal" else None; h.hide_render = False
            for q in s.high.values(): q.hide_render = q is not h
            only([h, o], o); bpy.ops.object.bake(type="NORMAL" if what == "normal" else "EMIT", use_selected_to_active=True, cage_extrusion=getattr(s, "cage", .035), max_ray_distance=.12, margin=max(4, size // 170), use_clear=False, normal_space="TANGENT")
            if back: back()
            bake.log or print("baked", what, k, round(time.time() - t0), "s", flush=True)
        a = np.empty(size * size * 4, np.float32); im.pixels.foreach_get(a); img[what] = a.reshape(size, size, 4)[::-1]
    return img

bake.log = True

def slotmask(lows, size, free):
    """1 where the part's own colour should show through"""
    from PIL import ImageDraw
    im = Image.new("L", (size, size), 0); d = ImageDraw.Draw(im)
    for k, o in lows.items():
        if k.split("_")[1] not in free: continue
        o.data.calc_loop_triangles(); uv = o.data.uv_layers[0].data
        for t in o.data.loop_triangles: q = [(uv[i].uv[0] * size, (1 - uv[i].uv[1]) * size) for i in t.loops]; d.polygon(q, fill=255, outline=255)
    from PIL import ImageFilter
    return np.asarray(im.filter(ImageFilter.MaxFilter(9))) > 0

def pictures(name, img, lows, size):
    os.makedirs(OUT + "/textures", exist_ok=True); c = img["color"][..., :3].clip(0, 1); srgb8 = np.where(c <= .0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - .055); mid = 140 / 255; free = slotmask(lows, size, ("Paint", "Team", "Stealth"))
    f = srgb8.mean(2); dark = np.clip(1 - f / mid, 0, 1); lite = np.clip((f - mid) / (.90 - mid), 0, 1); a = np.maximum(dark, lite); col = np.where((lite > dark)[..., None], np.maximum(srgb8, .86), .04)
    tint = srgb8.max(2) - srgb8.min(2); solid_ = tint > .22; a = np.where(solid_, 1, a); col = np.where(solid_[..., None], srgb8, col)
    a = np.where(free, a, 1); col = np.where(free[..., None], col, srgb8); rgba = np.concatenate([col, a[..., None]], 2)
    Image.fromarray((rgba * 255 + .5).astype(np.uint8), "RGBA").save(f"{OUT}/textures/{name}_Color.png", optimize=True); n = img["normal"][..., :3]; n = np.where(img["normal"][..., 3:] > .01, n, (.5, .5, 1))
    Image.fromarray((n.clip(0, 1) * 255 + .5).astype(np.uint8)).save(f"{OUT}/textures/{name}_Normal.png", optimize=True)
    for i, w in ((0, "Roughness"), (1, "Metalness")): Image.fromarray((img["rm"][..., i].clip(0, 1) * 255 + .5).astype(np.uint8)).resize((size // 2,) * 2, Image.LANCZOS).save(f"{OUT}/textures/{name}_{w}.png", optimize=True)

# ---- files ----------------------------------------------------------------------------------------------------
def write(path, setname, objs, to):
    info = {}; n0 = 1; os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        f.write(f"# {setname}: one object per piece and colour slot. Units are studs, -Z is forward. Pictures: see LIST.md\n")
        for k, o in objs.items():
            m = o.data; m.calc_loop_triangles(); v = np.array([to(x.co) for x in m.vertices]); uv = m.uv_layers[0].data; nn = m.corner_normals; o0 = np.array(to((0, 0, 0))); J = np.stack([np.array(to(e)) - o0 for e in ((1, 0, 0), (0, 1, 0), (0, 0, 1))], 1); J = np.linalg.inv(J).T
            f.write(f"o {setname}_{k}\n"); f.writelines("v %.4f %.4f %.4f\n" % tuple(p) for p in v); L = [l for t in m.loop_triangles for l in t.loops]; f.writelines("vt %.5f %.5f\n" % tuple(uv[l].uv) for l in L)
            for l in L: q = J @ np.array(nn[l].vector); q /= np.linalg.norm(q) + 1e-9; f.write("vn %.4f %.4f %.4f\n" % tuple(q))
            i = 0; f.write("s 1\n")
            for t in m.loop_triangles: f.write("f " + " ".join(f"{t.vertices[j] + n0}/{write.t + i + j}/{write.t + i + j}" for j in range(3)) + "\n"); i += 3
            n0 += len(v); write.t += len(L); lo, hi = v[[x for t in m.loop_triangles for x in t.vertices]].min(0), v[[x for t in m.loop_triangles for x in t.vertices]].max(0); info[f"{setname}_{k}"] = dict(tris=len(m.loop_triangles), size=(hi - lo).round(3).tolist(), center=((hi + lo) / 2).round(3).tolist())
    write.t = 1; return info
write.t = 1

def unwrap(s, lows):
    L = list(lows.values()); only(L); bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.smart_project(angle_limit=math.radians(float(os.environ.get("ANG", 66))), island_margin=.002, area_weight=.2); bpy.ops.uv.select_all(action="SELECT"); bpy.ops.uv.average_islands_scale(); bpy.ops.object.mode_set(mode="OBJECT")
    for k, f in s.small.items():
        if k in lows: u = lows[k].data.uv_layers[0].data; a = np.empty(len(u) * 2, np.float32); u.foreach_get("uv", a); u.foreach_set("uv", a * f)
    only(L); bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.select_all(action="SELECT"); bpy.ops.uv.pack_islands(rotate=True, scale=True, margin_method="FRACTION", margin=float(os.environ.get("MAR", .0014))); bpy.ops.object.mode_set(mode="OBJECT")
    top = max(float(u.uv[i]) for o in L for u in o.data.uv_layers[0].data for i in (0, 1))
    if top > .998:                                                                                 # the packer sometimes runs over the edge
        for o in L: u = o.data.uv_layers[0].data; q = np.empty(len(u) * 2, np.float32); u.foreach_get("uv", q); u.foreach_set("uv", q * (.998 / top))
    area = 0
    for o in L:
        o.data.calc_loop_triangles(); u = o.data.uv_layers[0].data
        for q in o.data.loop_triangles: a, b, c = (u[x].uv for x in q.loops); area += abs((b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)) / 2
    print("picture used", round(area * 100), "%", flush=True)

def main(name, size=2048):
    bpy.ops.wm.read_factory_settings(use_empty=True); s = globals()[name](); keep = {*s.high.values(), *getattr(s, "proxy", {}).values()}
    for o in list(bpy.data.objects):
        if o not in keep: bpy.data.objects.remove(o)
    small, lows = {}, {}
    for k, (h, menu, fly, cuts) in s.low.items():
        if h not in small: small[h] = getattr(s, "proxy", {}).get(h) or decimate(copy(s.high[h], "S_" + h), menu)
        if cuts is None: lows[k] = copy(small[h], "L_" + k)
        else: lows[k] = join([cut(copy(small[h], "x"), c) for c in cuts], "L_" + k)
        o = lows[k]; o.data.shade_smooth(); o.data.set_sharp_from_angle(angle=math.radians(48)); [o.data.attributes.remove(o.data.attributes[a]) for a in ("wear",) if a in o.data.attributes]
        while o.data.uv_layers: o.data.uv_layers.remove(o.data.uv_layers[0])
        o.data.uv_layers.new(name="UV")
    for o in small.values(): bpy.data.objects.remove(o)
    unwrap(s, lows)
    if os.environ.get("DRY"): return
    img = bake(s, lows, size); np.savez_compressed(work(name + "_bake.npz"), **{k: v.astype(np.float16) for k, v in img.items()}); pictures(name, img, lows, size)
    info = {"menu": write(f"{OUT}/meshes/{name}Menu.obj", name + "Menu", lows, s.to)}; fly = {}
    for k, (h, menu, f, cuts) in s.low.items():
        if f or k == "fuselage_Team": fly[k] = decimate(copy(lows[k], "F_" + k), f or 60); fly[k].data.set_sharp_from_angle(angle=math.radians(48))
    info["fly"] = write(f"{OUT}/meshes/{name}.obj", name, fly, s.to); json.dump(info, open(work(name + ".json"), "w"), indent=1)
    for w, d in info.items(): print(name, w, sum(x["tris"] for x in d.values()), {k.split("_", 1)[1]: x["tris"] for k, x in d.items()}, flush=True)
if __name__ == "__main__": main(sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 2048)
