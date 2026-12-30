"""Renders a parts dump (tools/harness/dump.luau) roughly as Roblox's Future lighting would show it.

python3 tools/blender/render_dump.py build/house.json out_dir [--views views.json] [--only name,name] [--size 960x540] [--samples 20]
views.json: [{"name": "kitchen1", "from": [x,y,z], "at": [x,y,z], "fov": 66}]   (fov is vertical, like Roblox)

It is an approximation: no global illumination on purpose (Roblox has none), flat ambient with contact darkening,
procedural stand-ins for the built-in materials. Good for layout, colour and proportion, not a promise of the final look.
"""
import bpy, json, math, sys, os, argparse
import numpy as np

ap = argparse.ArgumentParser()
ap.add_argument("dump"); ap.add_argument("out")
ap.add_argument("--views"); ap.add_argument("--only", default="")
ap.add_argument("--size", default="960x540"); ap.add_argument("--samples", type=int, default=20)
ap.add_argument("--sun", type=float, default=4.0); ap.add_argument("--ambient", type=float, default=0.36)
ap.add_argument("--exposure", type=float, default=0.0)
ap.add_argument("--threads", type=int, default=2)
a = ap.parse_args()
data = json.load(open(a.dump))
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

# Roblox (x, y up, z) -> Blender (x, -z, y)
def B(p): return np.stack([p[..., 0], -p[..., 2], p[..., 1]], -1)

# ---- unit shapes -------------------------------------------------------------------------------------
def cube():
    v = np.array([[x, y, z] for x in (-.5, .5) for y in (-.5, .5) for z in (-.5, .5)])
    f = [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]
    return v, f, [False] * 6
def cylinder(n=20):
    t = np.arange(n) * 2 * math.pi / n
    ring = np.stack([np.zeros(n), np.cos(t) * .5, np.sin(t) * .5], -1)
    v = np.concatenate([ring - [.5, 0, 0], ring + [.5, 0, 0]])
    f = [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)]
    s = [True] * n
    f += [list(range(n))[::-1], [n + i for i in range(n)]]; s += [False, False]
    return v, f, s
def sphere(n=16, m=10):
    v = [[0, .5, 0]]
    for j in range(1, m):
        p = math.pi * j / m
        for i in range(n):
            q = 2 * math.pi * i / n
            v.append([.5 * math.sin(p) * math.cos(q), .5 * math.cos(p), .5 * math.sin(p) * math.sin(q)])
    v.append([0, -.5, 0]); L = len(v) - 1; f = []
    for i in range(n):
        f.append([0, 1 + (i + 1) % n, 1 + i]); f.append([L, L - n + i, L - n + (i + 1) % n])
    for j in range(m - 2):
        for i in range(n):
            f.append([1 + j * n + i, 1 + j * n + (i + 1) % n, 1 + (j + 1) * n + (i + 1) % n, 1 + (j + 1) * n + i])
    return np.array(v), f, [True] * len(f)
def wedge():
    v = np.array([[-.5, -.5, -.5], [.5, -.5, -.5], [-.5, -.5, .5], [.5, -.5, .5], [-.5, .5, .5], [.5, .5, .5]])
    return v, [[0, 1, 3, 2], [2, 3, 5, 4], [0, 4, 5, 1], [0, 2, 4], [1, 5, 3]], [False] * 5
_soft = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "soft/soft.json")))   # the rounded kit of Shared/Soft
SOFT_N = {k: np.array(g["n"]).reshape(-1, 3) for k, g in _soft.items()}
SHAPES = {"Block": cube(), "Cylinder": cylinder(), "Ball": sphere(), "Egg": sphere(), "Wedge": wedge()}
SHAPES.update({k: (np.array(g["p"]).reshape(-1, 3), np.array(g["i"]).reshape(-1, 3).tolist(), [True] * (len(g["i"]) // 3)) for k, g in _soft.items()})

# ---- materials ------------------------------------------------------------------------------------------
def material(name):
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; N = nt.nodes; Lk = nt.links; N.clear()
    def node(t, **k):
        n = N.new(t)
        for key, val in k.items():
            if hasattr(n, key): setattr(n, key, val)
        return n
    def attr(n): x = node("ShaderNodeAttribute"); x.attribute_name = n; return x
    col, uvw, ref = attr("pcol"), attr("puvw"), attr("pref")
    def noise(scale, stretch=(1, 1, 1), detail=4.0):
        mp = node("ShaderNodeMapping"); mp.inputs["Scale"].default_value = stretch
        Lk.new(uvw.outputs["Vector"], mp.inputs[0])
        t = node("ShaderNodeTexNoise"); t.inputs["Scale"].default_value = scale; t.inputs["Detail"].default_value = detail
        Lk.new(mp.outputs[0], t.inputs["Vector"]); return t.outputs[0]
    def ramp(f, lo, hi, p0=.3, p1=.7):
        r = node("ShaderNodeMapRange"); r.inputs[1].default_value = p0; r.inputs[2].default_value = p1
        r.inputs[3].default_value = lo; r.inputs[4].default_value = hi; Lk.new(f, r.inputs[0]); return r.outputs[0]
    def mul(c, f):
        v = node("ShaderNodeVectorMath"); v.operation = "SCALE"; Lk.new(c, v.inputs[0]); Lk.new(f, v.inputs[3]); return v.outputs[0]
    base = col.outputs["Color"]; bump = None; rough = .55; metal = 0.0; bs = .15
    if name in ("Wood", "WoodPlanks"):
        g = noise(.9, (.09, 1.6, 1.6)); base = mul(base, ramp(g, .74, 1.14)); bump = g; rough = .42; bs = .12
    elif name == "Marble":
        g = noise(.09, detail=9); w = node("ShaderNodeMath"); w.operation = "SUBTRACT"; w.inputs[1].default_value = .5; Lk.new(g, w.inputs[0])
        ab = node("ShaderNodeMath"); ab.operation = "ABSOLUTE"; Lk.new(w.outputs[0], ab.inputs[0])
        base = mul(base, ramp(ab.outputs[0], .74, 1.0, 0, .035)); rough = .16
    elif name in ("Fabric", "Carpet"):
        g = noise(3.4, detail=2); base = mul(base, ramp(g, .82, 1.1)); bump = g; rough = .95; bs = .3
    elif name == "Leather":
        g = noise(1.5, detail=5); base = mul(base, ramp(g, .84, 1.12)); bump = g; rough = .4; bs = .12
    elif name in ("Metal", "DiamondPlate", "Foil"):
        g = noise(.35, detail=6); base = mul(base, ramp(g, .86, 1.08)); rough = .3; metal = .85
    elif name in ("Brick",):
        t = node("ShaderNodeTexBrick"); t.inputs["Scale"].default_value = .16
        t.inputs["Color1"].default_value = (1, 1, 1, 1); t.inputs["Color2"].default_value = (.72, .72, .72, 1); t.inputs["Mortar"].default_value = (.5, .5, .5, 1)
        Lk.new(uvw.outputs["Vector"], t.inputs["Vector"])
        mm = node("ShaderNodeVectorMath"); mm.operation = "MULTIPLY"; Lk.new(base, mm.inputs[0]); Lk.new(t.outputs[0], mm.inputs[1]); base = mm.outputs[0]; rough = .85
    elif name in ("Grass", "LeafyGrass"):
        g = noise(.5, detail=8); base = mul(base, ramp(g, .5, 1.3)); bump = g; rough = .9; bs = 1
    elif name in ("Plaster", "Concrete", "Limestone", "Sand", "Slate", "Pavement", "Pebble", "Ground", "RoofShingles"):
        g = noise(.25, detail=9); base = mul(base, ramp(g, .93, 1.05)); bump = g; rough = .8; bs = .1
    elif name == "SmoothPlastic": rough = .34
    out = node("ShaderNodeOutputMaterial")
    if name == "Neon":
        e = node("ShaderNodeEmission"); e.inputs[1].default_value = 1.5; Lk.new(base, e.inputs[0]); Lk.new(e.outputs[0], out.inputs[0]); return m
    p = node("ShaderNodeBsdfPrincipled"); Lk.new(base, p.inputs["Base Color"]); p.inputs["Roughness"].default_value = rough
    p.inputs["Metallic"].default_value = metal
    if name == "SmoothPlastic" or metal:
        # reflectance makes it shinier
        r = node("ShaderNodeMapRange"); r.inputs[1].default_value = 0; r.inputs[2].default_value = .25; r.inputs[3].default_value = rough; r.inputs[4].default_value = .14
        Lk.new(ref.outputs["Fac"], r.inputs[0]); Lk.new(r.outputs[0], p.inputs["Roughness"])
    if bump is not None:
        b = node("ShaderNodeBump"); b.inputs["Strength"].default_value = bs; Lk.new(bump, b.inputs["Height"]); Lk.new(b.outputs[0], p.inputs["Normal"])
    # flat ambient, darkened where surfaces meet
    ao = node("ShaderNodeAmbientOcclusion"); ao.inputs["Distance"].default_value = 26; ao.samples = 4
    pw = node("ShaderNodeMath"); pw.operation = "POWER"; pw.inputs[1].default_value = 1.15; Lk.new(ao.outputs["AO"], pw.inputs[0])
    k = node("ShaderNodeMath"); k.operation = "MULTIPLY"; k.inputs[1].default_value = a.ambient * (.5 if metal else 1); Lk.new(pw.outputs[0], k.inputs[0])
    Lk.new(base, p.inputs["Emission Color"]); Lk.new(k.outputs[0], p.inputs["Emission Strength"])
    surface = p.outputs[0]
    if name == "Glass":
        tr = node("ShaderNodeBsdfTransparent"); mix = node("ShaderNodeMixShader"); tt = attr("ptra")
        p.inputs["Roughness"].default_value = .05; p.inputs["Emission Strength"].default_value = .3
        for l in list(nt.links):
            if l.to_socket == p.inputs["Emission Strength"]: nt.links.remove(l)
        Lk.new(tt.outputs["Fac"], mix.inputs[0]); Lk.new(surface, mix.inputs[1]); Lk.new(tr.outputs[0], mix.inputs[2]); surface = mix.outputs[0]
    Lk.new(surface, out.inputs[0]); return m

# ---- one mesh per material ----------------------------------------------------------------------------------
rng = np.random.default_rng(3); groups = {}
for p in data["parts"]:
    if p["t"] >= .98: continue
    groups.setdefault(("Glass" if p["t"] > .2 else p["m"], p["h"] and p["t"] < .2), []).append(p)
def lin(c): return [x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4 for x in c]
for (mat, shadow), parts in groups.items():
    V, F, S, C, U, R, T, NN = [], [], [], [], [], [], [], []; off = 0
    for p in parts:
        v, f, s = SHAPES.get(p["s"], SHAPES["Block"]); size = np.array(p["z"]); loc = v * size
        c = p["c"]; rot = np.array(c[3:]).reshape(3, 3)
        V.append(B(loc @ rot.T + np.array(c[:3])))
        order = np.argsort(-size, kind="stable")   # longest axis first: grain runs along it
        nm = SOFT_N.get(p["s"]); q = np.zeros((len(v), 3)) if nm is None else (nm / size) @ rot.T; q = B(q / np.maximum(np.linalg.norm(q, axis=1), 1e-9)[:, None]); NN.append(q)
        n = len(v); U.append(loc[:, order] + rng.uniform(-500, 500, 3)); C.append(np.tile(lin(p["k"]) + [1], (n, 1)))
        R.append(np.full(n, p["r"])); T.append(np.full(n, p["t"]))
        F += [[i + off for i in face] for face in f]; S += s; off += n
    me = bpy.data.meshes.new(mat); me.from_pydata(np.concatenate(V).tolist(), [], F)
    me.polygons.foreach_set("use_smooth", S)
    me.attributes.new("pcol", "FLOAT_COLOR", "POINT").data.foreach_set("color", np.concatenate(C).ravel())
    me.attributes.new("puvw", "FLOAT_VECTOR", "POINT").data.foreach_set("vector", np.concatenate(U).ravel())
    me.attributes.new("pref", "FLOAT", "POINT").data.foreach_set("value", np.concatenate(R))
    me.attributes.new("ptra", "FLOAT", "POINT").data.foreach_set("value", np.concatenate(T))
    me.materials.append(bpy.data.materials.get(mat) or material(mat)); me.update()
    if np.abs(NN := np.concatenate(NN)).sum() > 0: me.normals_split_custom_set_from_vertices(NN.tolist())     # zero: Blender's own
    ob = bpy.data.objects.new(mat, me); scene.collection.objects.link(ob); ob.visible_shadow = bool(shadow)

# ---- terrain: union of balls and blocks on a 4 stud grid, softened, like Roblox smooths its voxels --------------
if os.path.exists(a.dump + ".terrain.json"):
    TC = {"Grass": (146, 178, 84), "LeafyGrass": (122, 164, 72), "Mud": (128, 104, 78), "Ground": (84, 126, 62)}
    lumps = json.load(open(a.dump + ".terrain.json"))
    for tm in TC:
        for far in (0, 1):
            V, F = [], []
            for l in lumps:
                if l["m"] != tm or (l["at"][2] > 500) != bool(far): continue
                v, f, _ = SHAPES["Block" if l.get("size") else "Ball"]; n = sum(map(len, V))
                V.append(B(v * np.array(l.get("size") or [2 * l["r"]] * 3) + np.array(l["at"]))); F += [[i + n for i in face] for face in f]
            if not V: continue
            V = np.concatenate(V); me = bpy.data.meshes.new("terrain"); me.from_pydata(V.tolist(), [], F)
            ob = bpy.data.objects.new("terrain", me); scene.collection.objects.link(ob)
            rm = ob.modifiers.new("r", "REMESH"); rm.mode = "VOXEL"; rm.voxel_size = 10 if far else 4
            tx = bpy.data.textures.new("t", "CLOUDS"); tx.noise_scale = 7
            if tm in ("LeafyGrass", "Ground"): dm = ob.modifiers.new("d", "DISPLACE"); dm.texture = tx; dm.strength = 6; dm.texture_coords = "GLOBAL"
            bpy.context.view_layer.update(); me2 = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
            ob.modifiers.clear(); ob.data = me2; n = len(me2.vertices); co3 = np.empty(n * 3); me2.vertices.foreach_get("co", co3)
            me2.attributes.new("pcol", "FLOAT_COLOR", "POINT").data.foreach_set("color", np.tile(lin([x / 255 for x in TC[tm]]) + [1], (n, 1)).ravel())
            me2.attributes.new("puvw", "FLOAT_VECTOR", "POINT").data.foreach_set("vector", co3)
            me2.polygons.foreach_set("use_smooth", [True] * len(me2.polygons)); me2.materials.clear()
            me2.materials.append(bpy.data.materials.get(tm if tm != "Mud" else "Ground") or material(tm if tm != "Mud" else "Ground"))

# ---- light -------------------------------------------------------------------------------------------------------
for l in data["lights"]:
    pos = np.array(l["c"][:3]); d = bpy.data.lights.new("l", "POINT")
    d.color = lin(l["k"]); d.energy = l["b"] * l["range"] ** 2 * 5.5; d.shadow_soft_size = 1.5; d.use_shadow = l["shadows"]
    o = bpy.data.objects.new("l", d); o.location = B(pos).tolist(); scene.collection.objects.link(o)
sun = bpy.data.lights.new("sun", "SUN"); sun.energy = a.sun; sun.angle = .02; sun.color = (1, .93, .82)
so = bpy.data.objects.new("sun", sun); scene.collection.objects.link(so)
from mathutils import Vector
to_sun = Vector(B(np.array([.35, .49, .80])).tolist()); so.rotation_euler = to_sun.to_track_quat("Z", "Y").to_euler()
w = bpy.data.worlds.new("w"); scene.world = w; w.use_nodes = True; bg = w.node_tree.nodes["Background"]
bg.inputs[0].default_value = (.62, .74, .86, 1); bg.inputs[1].default_value = .9

scene.render.engine = "CYCLES"; cy = scene.cycles; cy.device = "CPU"; cy.samples = a.samples; cy.use_adaptive_sampling = True
cy.use_denoising = True; cy.max_bounces = 6; cy.diffuse_bounces = 0; cy.glossy_bounces = 2; cy.transparent_max_bounces = 12; cy.sample_clamp_indirect = 3
try: cy.denoiser = "OPENIMAGEDENOISE"
except Exception as e: print("denoiser", e)
scene.render.threads_mode = "FIXED"; scene.render.threads = a.threads
W, H = map(int, a.size.split("x")); scene.render.resolution_x = W; scene.render.resolution_y = H
scene.view_settings.view_transform = "Standard"; scene.view_settings.exposure = a.exposure
scene.render.use_persistent_data = True
cam = bpy.data.cameras.new("c"); co = bpy.data.objects.new("c", cam); scene.collection.objects.link(co); scene.camera = co
cam.sensor_fit = "VERTICAL"; cam.clip_start = .3; cam.clip_end = 3000
os.makedirs(a.out, exist_ok=True); only = [x for x in a.only.split(",") if x]
for v in json.load(open(a.views)):
    if only and v["name"] not in only: continue
    f, t = Vector(B(np.array(v["from"], float)).tolist()), Vector(B(np.array(v["at"], float)).tolist())
    co.location = f; co.rotation_euler = (t - f).to_track_quat("-Z", "Y").to_euler(); cam.angle = math.radians(v.get("fov", 66))
    scene.render.filepath = os.path.join(os.path.abspath(a.out), v["name"] + ".png"); bpy.ops.render.render(write_still=True)
    print("rendered", v["name"], flush=True)
