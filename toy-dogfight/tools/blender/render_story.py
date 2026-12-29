"""Renders the moments of a cutscene written by tools/harness/dump_story.luau, close to what Roblox shows: its shapes, materials, ambient,
sun, lamps, beams, colour correction and depth of field. python3 tools/blender/render_story.py story.json out_dir [--only 3,5] [--size 960x443]
Shapes and materials come from render_dump.py next to it."""
import sys, os, json, math, argparse
import numpy as np
ap = argparse.ArgumentParser(); ap.add_argument("story"); ap.add_argument("outdir"); ap.add_argument("--only", default="")
ap.add_argument("--size", default="960x443"); ap.add_argument("--samples", type=int, default=20); ap.add_argument("--threads", type=int, default=3); ap.add_argument("--plain", action="store_true")
A = ap.parse_args(); frames = json.load(open(A.story))
here = os.path.dirname(os.path.abspath(__file__)); src = open(os.path.join(here, "render_dump.py")).read()
house = A.story + ".house.json"; real = os.path.exists(house)
empty = A.story + ".empty.json"; json.dump({"parts": [], "lights": []}, open(empty, "w"))
sys.argv = ["x", house if real else empty, A.outdir, "--ambient", "1"]
head, rest = src.split("# ---- one mesh per material"); mesh, rest = rest.split("# ---- terrain"); terrain, light = rest.split("# ---- light ---")
g = {}; exec(head.replace("def sphere(n=16, m=10)", "def sphere(n=28, m=18)").replace("def cylinder(n=20)", "def cylinder(n=32)"), g)
mesh, terrain = "# " + mesh, "# " + terrain
import bpy
from mathutils import Vector
scene, B, lin = g["scene"], g["B"], None
def world(p): return Vector(B(np.array(p, float)).tolist())

amb = []
def tune():  # ambient as a colour, set per moment
    for m in bpy.data.materials:
        if m.get("tuned") or not m.use_nodes: continue
        m["tuned"] = 1; p = m.node_tree.nodes.get("Principled BSDF")
        if not p: continue
        s = p.inputs["Emission Color"]; l = s.links[0]; v = m.node_tree.nodes.new("ShaderNodeVectorMath"); v.operation = "MULTIPLY"
        frm = l.from_socket; m.node_tree.links.remove(l); m.node_tree.links.new(frm, v.inputs[0]); m.node_tree.links.new(v.outputs[0], s); amb.append(v)
        for n in m.node_tree.nodes:
            if n.type == "AMBIENT_OCCLUSION": n.inputs["Distance"].default_value = 7
def lamps(ls):
    out = []
    for l in ls:
        if l["b"] <= 0: continue
        spot = l["kind"] == "SpotLight"; d = bpy.data.lights.new("l", "SPOT" if spot else "POINT")
        d.color = lin(l["k"]); d.energy = l["b"] * l["range"] ** 2 * (2.6 if spot else 1.6); d.shadow_soft_size = .5; d.use_shadow = l["shadows"]
        o = bpy.data.objects.new("l", d); c = l["c"]; o.location = world(c[:3]); scene.collection.objects.link(o)
        if spot:
            d.spot_size = math.radians(l["angle"]); d.spot_blend = .5; r = np.array(c[3:]).reshape(3, 3)
            o.rotation_euler = world((r @ np.array([0, 0, 1])).tolist()).to_track_quat("Z", "Y").to_euler()
        out.append(o)
    return out
def flat(name, strength):
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear(); o = nt.nodes.new("ShaderNodeOutputMaterial")
    c = nt.nodes.new("ShaderNodeAttribute"); c.attribute_name = "pcol"; e = nt.nodes.new("ShaderNodeEmission"); nt.links.new(c.outputs["Color"], e.inputs[0]); e.inputs[1].default_value = strength
    if name == "beam":
        t = nt.nodes.new("ShaderNodeBsdfTransparent"); a = nt.nodes.new("ShaderNodeAddShader"); nt.links.new(e.outputs[0], a.inputs[0]); nt.links.new(t.outputs[0], a.inputs[1]); nt.links.new(a.outputs[0], o.inputs[0])
    else: nt.links.new(e.outputs[0], o.inputs[0])
    m["tuned"] = 1; return m
def strip(points, colors, name, strength=1.0):
    me = bpy.data.meshes.new(name); n = len(points) // 2
    me.from_pydata([list(world(p)) for p in points], [], [[2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2] for i in range(n - 1)])
    me.attributes.new("pcol", "FLOAT_COLOR", "POINT").data.foreach_set("color", np.array([list(c) + [1] for c in colors]).ravel())
    me.materials.append(bpy.data.materials.get(name) or flat(name, strength)); o = bpy.data.objects.new(name, me); scene.collection.objects.link(o)
    o.visible_shadow = False; o.visible_glossy = False; return o

g["bpy"] = bpy; exec(mesh, g); lin = g["lin"]
if real:
    exec(terrain, g); lamps(g["data"]["lights"])
tune()
sun = bpy.data.lights.new("sun", "SUN"); sun.angle = .012; so = bpy.data.objects.new("sun", sun); scene.collection.objects.link(so)
w = bpy.data.worlds.new("w"); scene.world = w; w.use_nodes = True; bg = w.node_tree.nodes["Background"]
scene.render.engine = "CYCLES"; cy = scene.cycles; cy.device = "CPU"; cy.samples = A.samples; cy.use_adaptive_sampling = True; cy.use_denoising = True
cy.max_bounces = 8; cy.diffuse_bounces = 0; cy.glossy_bounces = 1; cy.transparent_max_bounces = 24; cy.sample_clamp_indirect = 3
cy.denoiser = "OPENIMAGEDENOISE"; scene.render.threads_mode = "FIXED"; scene.render.threads = A.threads
W, H = map(int, A.size.split("x")); scene.render.resolution_x = W; scene.render.resolution_y = H; scene.view_settings.view_transform = "Raw"
scene.render.image_settings.file_format = "OPEN_EXR"; scene.render.use_persistent_data = False
cam = bpy.data.cameras.new("c"); co = bpy.data.objects.new("c", cam); scene.collection.objects.link(co); scene.camera = co; cam.sensor_fit = "VERTICAL"; cam.clip_start = .1; cam.clip_end = 6000
os.makedirs(A.outdir, exist_ok=True)
from PIL import Image, ImageDraw, ImageFont
def font(size):
    for f in ("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf"):
        if os.path.exists(f): return ImageFont.truetype(f, size)
    return ImageFont.load_default(size)
def soft(x, r):
    for axis in (0, 1, 0, 1):
        pad = [(0, 0)] * 3; pad[axis] = (r + 1, r); c = np.cumsum(np.pad(x, pad, "edge"), axis)
        n = x.shape[axis]; x = (np.take(c, range(2 * r + 1, n + 2 * r + 1), axis) - np.take(c, range(n), axis)) / (2 * r + 1)
    return x
def grade(path, f, out):
    im = bpy.data.images.load(path); im.colorspace_settings.name = "Non-Color"; x = np.array(im.pixels[:], np.float32).reshape(H, W, 4)[::-1, :, :3].copy(); bpy.data.images.remove(im); os.remove(path)
    x *= 2 ** f["exposure"]; b = np.clip(x - .9, 0, 3)
    x += (soft(b, H // 60) * .5 + soft(b, H // 18) * .35) * f["bloom"]
    x = np.clip(np.where(x > .7, .7 + .3 * (1 - np.exp(-(x - .7) / .45)), x), 0, 1) ** (1 / 2.2)  # a soft shoulder
    x = x * np.array(f["tint"]); x = (x - .5) * (1 + f["contrast"]) + .5
    gray = x @ np.array([.3, .59, .11]); x = gray[..., None] + (x - gray[..., None]) * (1 + f["saturation"])
    yy, xx = np.mgrid[-1:1:H * 1j, -1:1:W * 1j]; x *= (1 - .32 * np.clip((xx ** 2 + yy ** 2 - .6) / 1.4, 0, 1))[..., None]
    p = Image.fromarray((np.clip(x, 0, 1) * 255).astype(np.uint8))
    if f.get("words") and not A.plain:
        d = ImageDraw.Draw(p); size = H // 13; fo = font(size); t = f["words"][0]; tw = d.textlength(t, font=fo); y = int(H * .8)
        d.text(((W - tw) / 2, y), t, font=fo, fill="white", stroke_width=max(2, size // 12), stroke_fill=(20, 14, 18))
        if len(f["words"]) > 1 and f["words"][1]:
            fs = font(size // 2); s = f["words"][1]; d.text(((W - d.textlength(s, font=fs)) / 2, y - size * .7), s, font=fs, fill=(255, 196, 90), stroke_width=2, stroke_fill=(20, 14, 18))
    p.save(out)
only = [int(x) for x in A.only.split(",") if x]
for i, f in enumerate(frames, 1):
    if only and i not in only: continue
    keep = set(bpy.data.objects); g["data"] = json.load(open(f["file"])); exec(mesh, g); tune(); lamps(g["data"]["lights"])
    for s in f["skies"]:
        r = np.array(s["c"][3:]).reshape(3, 3); o = np.array(s["c"][:3]); hw, hh, hd = np.array(s["z"]) / 2; P, C = [], []
        for t, c in s["k"]:
            for sx in (-1, 1): P.append(o + r @ np.array([sx * hw, hh - t * 2 * hh, hd + .3])); C.append(lin(c))
        strip(P, C, "skysheet", 1.0)
    for b in f["beams"]:
        a, e = np.array(b["a"]), np.array(b["b"]); eye = np.array(f["eye"]); P, C = [], []
        side = np.cross(e - a, eye - (a + e) / 2); side = side / np.linalg.norm(side); n = 10
        for lane in range(1):
            for j in range(n + 1):
                k = j / n; t = np.interp(k, [q[0] for q in b["t"]], [q[1] for q in b["t"]]); wd = b["w"][0] + (b["w"][1] - b["w"][0]) * k
                for sx in (-1, 1): P.append(a + (e - a) * k + side * sx * wd / 2); C.append([v * (1 - t) * b["b0"] for v in lin(b["k"])])
        strip(P, C, "beam")
    for v in amb: v.inputs[1].default_value = lin(f["ambient"])
    sun.energy = f["bright"]; sun.color = (1, .82, .62) if f["sun"][1] < .6 else (1, .95, .88); so.rotation_euler = world(f["sun"]).to_track_quat("Z", "Y").to_euler()
    bg.inputs[0].default_value = lin(f["outdoor"]) + [1]; bg.inputs[1].default_value = .6
    e, t = world(f["eye"]), world(f["at"]); co.location = e; q = (t - e).to_track_quat("-Z", "Y"); co.rotation_euler = q.to_euler()
    if f["roll"]: co.rotation_euler.rotate_axis("Z", math.radians(f["roll"]))
    cam.angle = math.radians(f["fov"]); cam.dof.use_dof = bool(f.get("blur"))
    if f.get("blur"): cam.dof.focus_distance = f["blur"][0]; cam.lens_unit = "MILLIMETERS"; cam.dof.aperture_fstop = max(.004, cam.lens / 1000 / (f["blur"][0] * 2.2 * f["blur"][0] / f["blur"][1] / 11))
    tmp = os.path.abspath(os.path.join(A.outdir, "tmp%d.exr" % i)); scene.render.filepath = tmp; bpy.ops.render.render(write_still=True)
    grade(tmp, f, os.path.join(A.outdir, f["name"] + ".png")); print("rendered", f["name"], flush=True)
    for ob in set(bpy.data.objects) - keep:
        d = ob.data; bpy.data.objects.remove(ob)
        if isinstance(d, bpy.types.Mesh): bpy.data.meshes.remove(d)
