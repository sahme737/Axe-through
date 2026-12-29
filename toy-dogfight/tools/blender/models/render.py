"""Renders model dumps the way Roblox shows them: only its real primitives, no bevels added.
python3 render.py dump.json out.png --cols 3 --view hero|top|back|side|front|sprue|train --cell 6.0 [--res 1200 --samples 24]
Models are laid out in a grid of separate small renders stitched into one sheet."""
import argparse, json, math, os, sys, tempfile
import bpy, numpy as np
from mathutils import Matrix, Vector

ap = argparse.ArgumentParser()
ap.add_argument("dump"); ap.add_argument("out")
ap.add_argument("--cols", type=int, default=3)
ap.add_argument("--view", default="hero")
ap.add_argument("--w", type=int, default=520); ap.add_argument("--h", type=int, default=400)
ap.add_argument("--samples", type=int, default=20)
ap.add_argument("--fit", type=float, default=0)     # half width in studs, 0 = automatic
ap.add_argument("--floor", default="wood")
ap.add_argument("--cull", action="store_true")      # paint back faces magenta: Roblox would not draw them
ap.add_argument("--cam", default="")            # "x,y,z,tx,ty,tz": stand here, look there (Roblox axes); needs --fit
ap.add_argument("--lens", type=float, default=60)
ap.add_argument("--threads", type=int, default=3)
a = ap.parse_args()

VIEWS = {  # camera direction in Roblox axes (x right, y up, z back)
    "hero": (-0.75, 0.52, -1.0), "frontz": (0.35, 0.42, 1.0), "back": (0.45, 0.42, 1.0), "top": (0, 1, 0.02), "side": (-1, 0.12, 0),
    "front": (0, 0.1, -1), "sprue": (0.0, 0.05, -1), "train": (-1, 0.42, -0.62), "low": (-0.8, -0.35, -0.8), "below": (0.02, -1, 0.02), "left": (-1, 0.05, 0.02), "right": (1, 0.05, 0.02), "chase": (0.12, 0.2, 1.0), "chaselow": (0.35, -0.4, 1.0),
}
R = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))  # Roblox (x,y,z) -> Blender (x,-z,y)

def lin(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

MATS = {}
def mat(p):
    key = (tuple(round(x, 3) for x in p["color"]), p["material"], round(p["reflect"], 2), round(p["clear"], 2))
    if key in MATS: return MATS[key]
    m = bpy.data.materials.new("m"); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*[lin(x) for x in p["color"]], 1)
    b.inputs["Roughness"].default_value = 0.32
    b.inputs["Coat Weight"].default_value = min(1, 0.25 + p["reflect"] * 3); b.inputs["Coat Roughness"].default_value = 0.08
    mt = p["material"]
    if mt == "Metal" or p["reflect"] >= 0.2 and p["clear"] == 0:
        b.inputs["Metallic"].default_value = 0.85; b.inputs["Roughness"].default_value = 0.25
    if mt in ("Fabric", "Wood", "Cardboard"):
        b.inputs["Coat Weight"].default_value = 0; b.inputs["Roughness"].default_value = 0.8
    if p["clear"] > 0:
        b.inputs["Alpha"].default_value = 1 - p["clear"]; b.inputs["Roughness"].default_value = 0.05
    if mt == "Neon":
        b.inputs["Emission Color"].default_value = b.inputs["Base Color"].default_value; b.inputs["Emission Strength"].default_value = 2
    if a.cull:
        n = m.node_tree; g = n.nodes.new("ShaderNodeNewGeometry"); e = n.nodes.new("ShaderNodeEmission"); mx = n.nodes.new("ShaderNodeMixShader"); o = n.nodes["Material Output"]
        e.inputs[0].default_value = (1, 0, 1, 1); n.links.new(g.outputs["Backfacing"], mx.inputs[0]); n.links.new(b.outputs[0], mx.inputs[1]); n.links.new(e.outputs[0], mx.inputs[2]); n.links.new(mx.outputs[0], o.inputs[0])
    MATS[key] = m
    return m

def prim(shape):
    if shape == "Block": bpy.ops.mesh.primitive_cube_add(size=1)
    elif shape == "Ball": bpy.ops.mesh.primitive_uv_sphere_add(segments=40, ring_count=20, radius=0.5)
    elif shape == "Cyl": bpy.ops.mesh.primitive_cylinder_add(vertices=128 if a.cam else 40, radius=0.5, depth=1, rotation=(0, math.pi / 2, 0))
    elif shape == "Wedge":
        me = bpy.data.meshes.new("w")
        h = 0.5  # full height at +Z, slope down to -Z
        vs = [(-h, -h, -h), (h, -h, -h), (h, -h, h), (-h, -h, h), (-h, h, h), (h, h, h)]
        me.from_pydata(vs, [], [(0, 1, 2, 3), (3, 2, 5, 4), (0, 4, 5, 1), (0, 3, 4), (1, 5, 2)])
        ob = bpy.data.objects.new("w", me); bpy.context.collection.objects.link(ob)
        bpy.context.view_layer.objects.active = ob
    ob = bpy.context.object if shape != "Wedge" else ob
    bpy.ops.object.select_all(action="DESELECT"); ob.select_set(True); bpy.context.view_layer.objects.active = ob
    if shape != "Wedge": bpy.ops.object.transform_apply(rotation=True, scale=True)
    me = ob.data
    if shape in ("Ball", "Cyl"):
        for poly in me.polygons: poly.use_smooth = shape == "Ball" or abs(poly.normal.x) < 0.5
    bpy.data.objects.remove(ob)
    return me

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.render.engine = "CYCLES"; sc.cycles.samples = a.samples; sc.cycles.use_denoising = True
sc.cycles.max_bounces = 6; sc.cycles.transparent_max_bounces = 12
sc.render.threads_mode = "FIXED"; sc.render.threads = a.threads
sc.render.resolution_x, sc.render.resolution_y = a.w, a.h
sc.view_settings.view_transform = "AgX" if False else "Standard"
sc.view_settings.look = "None"
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
nt = w.node_tree; bg = nt.nodes["Background"]
tc = nt.nodes.new("ShaderNodeTexCoord"); gr = nt.nodes.new("ShaderNodeValToRGB"); sep = nt.nodes.new("ShaderNodeSeparateXYZ")
nt.links.new(tc.outputs["Generated"], sep.inputs[0]); nt.links.new(sep.outputs["Z"], gr.inputs[0]); nt.links.new(gr.outputs[0], bg.inputs[0])
gr.color_ramp.elements[0].color = (0.32, 0.27, 0.22, 1); gr.color_ramp.elements[1].color = (0.95, 0.97, 1.0, 1)
gr.color_ramp.elements[0].position = 0.0; gr.color_ramp.elements[1].position = 0.6
bg.inputs[1].default_value = 0.55
def area(loc, size, power, col):
    l = bpy.data.lights.new("a", "AREA"); l.size = size; l.energy = power; l.color = col
    o = bpy.data.objects.new("a", l); bpy.context.collection.objects.link(o); o.location = loc
    o.rotation_euler = (Vector((0, 0, 0)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    return o
PR = {s: prim(s) for s in ("Block", "Ball", "Cyl", "Wedge")}

def floor_mat():
    m = bpy.data.materials.new("floor"); m.use_nodes = True; n = m.node_tree
    b = n.nodes["Principled BSDF"]; b.inputs["Roughness"].default_value = 0.35
    if a.floor == "wood":
        wv = n.nodes.new("ShaderNodeTexNoise"); mp = n.nodes.new("ShaderNodeMapping"); co = n.nodes.new("ShaderNodeTexCoord"); rp = n.nodes.new("ShaderNodeValToRGB")
        mp.inputs["Scale"].default_value = (1.2, 0.06, 1); wv.inputs["Scale"].default_value = 3; wv.inputs["Detail"].default_value = 6
        n.links.new(co.outputs["Object"], mp.inputs[0]); n.links.new(mp.outputs[0], wv.inputs["Vector"]); n.links.new(wv.outputs[0], rp.inputs[0]); n.links.new(rp.outputs[0], b.inputs["Base Color"])
        rp.color_ramp.elements[0].color = (0.16, 0.07, 0.03, 1); rp.color_ramp.elements[1].color = (0.42, 0.21, 0.1, 1)
        rp.color_ramp.elements[0].position = 0.35; rp.color_ramp.elements[1].position = 0.65
    else:
        b.inputs["Base Color"].default_value = (0.36, 0.45, 0.45, 1)
    return m
FM = floor_mat()
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); bpy.context.collection.objects.link(cam); sc.camera = cam
cam.data.lens = a.lens

UP = os.environ.get("UPLOAD", "/mnt/project-files/ToyDogfight/upload"); LOADED = {}; SKINS = {}
def upload(p):
    """a mesh of the upload folder in its pictures over the colour of the part, as SurfaceAppearance Overlay draws it"""
    name = p["key"].split("_")[0]; f = {"stand": "stand"}.get(name, name)
    if f not in LOADED:
        had = set(bpy.data.objects); bpy.ops.wm.obj_import(filepath=f"{UP}/meshes/{f}.obj", forward_axis="NEGATIVE_Z", up_axis="Y"); LOADED[f] = {}
        for o in set(bpy.data.objects) - had: LOADED[f][o.name.split(".")[0]] = (o.data, o.matrix_world.copy()); bpy.data.objects.remove(o)
    me, mw = LOADED[f][p["key"]]; ob = bpy.data.objects.new(p["key"], me); bpy.context.collection.objects.link(ob)
    vs = [mw @ v.co for v in me.vertices]; lo = Vector([min(v[i] for v in vs) for i in range(3)]); hi = Vector([max(v[i] for v in vs) for i in range(3)])
    c = p["cf"]; rot = Matrix(((c[3], c[4], c[5]), (c[6], c[7], c[8]), (c[9], c[10], c[11]))); s = p["size"]
    fit = Matrix.Diagonal(Vector([a_ / max(b_, 1e-3) for a_, b_ in zip((s[0], s[2], s[1]), hi - lo)])).to_4x4()
    M = (R @ rot @ R.inverted()).to_4x4(); M.translation = R @ Vector(c[:3])
    ob.matrix_world = M @ fit @ Matrix.Translation(-(lo + hi) / 2) @ mw
    kind = {"stand": "workshop"}.get(name, name.replace("Menu", "")); last = p["key"].split("_")[-1]
    flat = {"workshop_bench_Wood": "bench", "workshop_wall_Peg": "wall", "workshop_window_View": "window", "workshop_plans_PrintA": "blueprint_talon", "workshop_plans_PrintB": "blueprint_manta"}.get(p["key"])
    if not flat and (last == "Canopy" or name == "workshop" and last != "Baked"): m = mat(p)
    else:
        key = (kind, flat, tuple(p["color"]), p["clear"])
        if key not in SKINS:
            m = bpy.data.materials.new("skin"); m.use_nodes = True; t = m.node_tree; b = t.nodes["Principled BSDF"]
            def im(w):
                n = t.nodes.new("ShaderNodeTexImage"); n.image = bpy.data.images.load(f"{UP}/pictures/workshop_{flat}.png" if flat else f"{UP}/textures/{kind}_{w}.png", check_existing=True)
                n.image.colorspace_settings.name = "sRGB" if w == "Color" else "Non-Color"; n.image.alpha_mode = "CHANNEL_PACKED"; return n
            c_ = im("Color"); mix = t.nodes.new("ShaderNodeMix"); mix.data_type = "RGBA"; mix.inputs[6].default_value = (*[lin(x) for x in p["color"]], 1)
            t.links.new(c_.outputs[0], mix.inputs[7]); t.links.new(c_.outputs[1], mix.inputs[0]); t.links.new(mix.outputs[2], b.inputs["Base Color"])
            if not flat:
                t.links.new(im("Roughness").outputs[0], b.inputs["Roughness"]); t.links.new(im("Metalness").outputs[0], b.inputs["Metallic"])
                n = t.nodes.new("ShaderNodeNormalMap"); t.links.new(im("Normal").outputs[0], n.inputs["Color"]); t.links.new(n.outputs[0], b.inputs["Normal"])
            SKINS[key] = m
        m = SKINS[key]
    if not me.materials: me.materials.append(None)
    for sl in ob.material_slots: sl.link = "OBJECT"; sl.material = m
    return ob, [ob.matrix_world @ v.co for v in me.vertices]

def render(job):
    obs = []; pts = []
    for p in job["parts"]:
        if p["shape"] == "Upload":
            ob, vs = upload(p); obs.append(ob); pts.extend(vs); continue
        if p["shape"] == "Mesh":
            me = bpy.data.meshes.new("h"); me.from_pydata([R @ Vector(v) for v in p["verts"]], [], p["faces"])
            for poly in me.polygons: poly.use_smooth = True
            me.set_sharp_from_angle(angle=math.radians(50)); me.materials.append(mat(p))
            ob = bpy.data.objects.new("h", me); bpy.context.collection.objects.link(ob); obs.append(ob)
            pts.extend(v.co for v in me.vertices); continue
        c = p["cf"]; s = p["size"]
        rot = Matrix(((c[3], c[4], c[5]), (c[6], c[7], c[8]), (c[9], c[10], c[11])))
        M = (R @ rot @ Matrix.Diagonal(Vector(s))).to_4x4(); M.translation = R @ Vector(c[:3])
        ob = bpy.data.objects.new(p["name"], PR[p["shape"]]); bpy.context.collection.objects.link(ob)
        ob.matrix_world = M
        if not ob.data.materials: ob.data.materials.append(None)
        ob.material_slots[0].link = "OBJECT"; ob.material_slots[0].material = mat(p)
        obs.append(ob)
        for x in (-.5, .5):
            for y in (-.5, .5):
                for z in (-.5, .5): pts.append(M @ Vector((x, y, z)))
    d = VIEWS[a.view]; d = (R @ Vector(d)).normalized()
    lo = Vector([min(p[i] for p in pts) for i in range(3)]); hi = Vector([max(p[i] for p in pts) for i in range(3)])
    mid = (lo + hi) / 2
    cam.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    q = cam.rotation_euler.to_matrix(); rx, uy = q @ Vector((1, 0, 0)), q @ Vector((0, 1, 0))
    hw = max(abs((p - mid).dot(rx)) for p in pts); hh = max(abs((p - mid).dot(uy)) for p in pts)
    half = a.fit or max(hw, hh * a.w / a.h) * (1.25 if a.view == 'train' else 1.04)
    cam.location = mid + d * (half * 60 / 18 + 0.0)
    cam.data.clip_end = 2000
    if a.cam:
        c = [float(x) for x in a.cam.split(",")]; here, there = R @ Vector(c[:3]), R @ Vector(c[3:])
        cam.location = here; cam.rotation_euler = (here - there).to_track_quat("Z", "Y").to_euler(); mid = there
    if a.view not in ("sprue", "low", "below", "chaselow"):
        me = bpy.data.meshes.new("f"); z = lo.z - 0.02; k = 600 if a.cam else 200
        me.from_pydata([(-k, -k, z), (k, -k, z), (k, k, z), (-k, k, z)], [], [(0, 1, 2, 3)]); me.materials.append(FM)
        fl = bpy.data.objects.new("f", me); bpy.context.collection.objects.link(fl); obs.append(fl)
    k = half / 5
    cx = Vector(mid)
    for loc, size, power, col in [((-7, 8, 11), 5, 1500, (1, .95, .86)), ((9, 5, 7), 7, 500, (.86, .93, 1)), ((2, -11, 8), 5, 700, (1, 1, 1))]:
        if a.view in ("back",): loc = (-loc[0], -loc[1], loc[2])
        o = area([x * k for x in loc], size * k, power * k * k, col); o.location += cx; obs.append(o)
    f = os.path.join(tempfile.mkdtemp(), "r.png"); sc.render.filepath = f
    bpy.ops.render.render(write_still=True)
    im = bpy.data.images.load(f); px = np.array(im.pixels[:], dtype=np.float32).reshape(a.h, a.w, 4)[::-1]
    for o in obs: bpy.data.objects.remove(o)
    return px

from PIL import Image
tiles = [render(j) for j in json.load(open(a.dump))]
rows = math.ceil(len(tiles) / a.cols); g = 4
sheet = np.ones((rows * (a.h + g) - g, a.cols * (a.w + g) - g, 3), dtype=np.float32)
for i, t in enumerate(tiles):
    y, x = divmod(i, a.cols); sheet[y * (a.h + g):y * (a.h + g) + a.h, x * (a.w + g):x * (a.w + g) + a.w] = t[..., :3]
Image.fromarray((sheet.clip(0, 1) * 255).astype(np.uint8)).save(a.out)
