"""Shared helpers for the menu pictures: smooth lofts, blended bodies, worn materials, render settings.
Work files (textures, posters, raw renders) go to $MENU_WORK."""
import bpy, math, os, sys
import numpy as np
from scipy.interpolate import PchipInterpolator
from mathutils import Vector, Matrix, Euler

HERE = os.path.dirname(os.path.abspath(__file__))
WORK = os.environ.get("MENU_WORK", "/tmp/menu3"); os.makedirs(WORK, exist_ok=True)
FONTS = os.path.join(WORK, "fonts")
def work(n): return os.path.join(WORK, n)

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    return bpy.context.scene

def srgb(r, g, b):
    f = lambda c: (c / 255 / 12.92) if c / 255 <= .04045 else ((c / 255 + .055) / 1.055) ** 2.4
    return (f(r), f(g), f(b), 1.0)

# ---- mesh ---------------------------------------------------------------------------------------------
def mesh(name, v, f, smooth=True, mat=None, parent=None, wear=None, sharp=None):
    m = bpy.data.meshes.new(name); m.from_pydata([tuple(map(float, p)) for p in v], [], [tuple(int(i) for i in q) for q in f]); m.validate(); m.update()
    if smooth: m.shade_smooth()
    if sharp: m.set_sharp_from_angle(angle=math.radians(sharp))
    if wear is not None:
        a = m.attributes.new("wear", "FLOAT", "POINT"); a.data.foreach_set("value", np.asarray(wear, np.float32))
    o = bpy.data.objects.new(name, m); bpy.context.scene.collection.objects.link(o)
    if mat: m.materials.append(mat)
    if parent: o.parent = parent
    return o

def rings(rs, closed=True, caps=(True, True)):
    """rs: (n, k, 3). Quads between rings, fans over the ends."""
    rs = np.asarray(rs, float); n, k = rs.shape[:2]; v = rs.reshape(-1, 3).tolist(); f = []
    for i in range(n - 1):
        for j in range(k if closed else k - 1):
            a, b = i * k + j, i * k + (j + 1) % k
            f.append((a, b, b + k, a + k))
    for end, on in ((0, caps[0]), (n - 1, caps[1])):
        if on:
            c = len(v); v.append(rs[end].mean(0).tolist())
            for j in range(k):
                a, b = end * k + j, end * k + (j + 1) % k
                f.append((b, a, c) if end == 0 else (a, b, c))
    return v, f

def superring(cy, cz, hw, top, bot, n, k=72, nb=None):
    t = np.arange(k) * 2 * math.pi / k; c, s = np.cos(t), np.sin(t)
    nn = np.where(s >= 0, n, nb or n)
    y = np.sign(c) * np.abs(c) ** (2 / nn) * hw; z = np.sign(s) * np.abs(s) ** (2 / nn) * np.where(s >= 0, top, bot)
    return np.stack([cy + y, cz + z], -1)

def loft(st, per=10, k=72):
    """st rows: s, y centre, z centre, half width, height above, depth below, exponent(top)[, exponent(bottom)]"""
    st = np.array(st, float); x = st[:, 0]
    xs = np.unique(np.concatenate([np.linspace(a, b, per + 1) for a, b in zip(x, x[1:])]))
    p = [PchipInterpolator(x, st[:, i])(xs) for i in range(1, st.shape[1])]
    out = []
    for i, s in enumerate(xs):
        r = superring(*[q[i] for q in p[:6]], k=k, nb=p[6][i] if len(p) > 6 else None)
        out.append(np.concatenate([np.full((k, 1), s), r], 1))
    return np.array(out)

def bpyapply(o):
    dg = bpy.context.evaluated_depsgraph_get(); m = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); o.modifiers.clear(); o.data = m; return o

def boolean(o, other, op="DIFFERENCE"):
    m = o.modifiers.new("b", "BOOLEAN"); m.object = other; m.operation = op; m.solver = "EXACT"; bpyapply(o); bpy.data.objects.remove(other)
    return o

def blend(objs, voxel, smooth=8, factor=.5):
    """Union by voxels, then smoothing: gives the soft fillets of a cast model."""
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]; bpy.ops.object.join(); o = objs[0]
    m = o.modifiers.new("r", "REMESH"); m.mode = "VOXEL"; m.voxel_size = voxel; m.use_smooth_shade = True
    m = o.modifiers.new("s", "SMOOTH"); m.iterations = smooth; m.factor = factor
    return bpyapply(o)

def box(name, size, at=(0, 0, 0), rot=(0, 0, 0), bevel=.02, mat=None, parent=None, seg=3):
    x, y, z = [s / 2 for s in size]
    v = [(a, b, c) for a in (-x, x) for b in (-y, y) for c in (-z, z)]
    o = mesh(name, v, [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)], False, mat, parent)
    o.location = at; o.rotation_euler = [math.radians(r) for r in rot]
    if bevel: bev(o, bevel, seg)
    return o

def bev(o, w, seg=3, ang=35):
    m = o.modifiers.new("bev", "BEVEL"); m.width = w; m.segments = seg; m.limit_method = "ANGLE"; m.angle_limit = math.radians(ang); m.harden_normals = True
    o.data.shade_smooth(); return o

def lathe(name, prof, at=(0, 0, 0), rot=(0, 0, 0), k=64, mat=None, parent=None, sharp=30, closed=False):
    """prof: (radius, height) list turned round z."""
    t = np.arange(k) * 2 * math.pi / k
    rs = [np.stack([r * np.cos(t), r * np.sin(t), np.full(k, h)], -1) for r, h in prof]
    v, f = rings(rs, caps=(prof[0][0] > 1e-6 and not closed, prof[-1][0] > 1e-6 and not closed))
    o = mesh(name, v, [q[::-1] if len(q) == 4 else q for q in f] if False else f, True, mat, parent, sharp=sharp)
    o.location = at; o.rotation_euler = [math.radians(r) for r in rot]; return o

def cyl(name, r, h, at=(0, 0, 0), rot=(0, 0, 0), bevel=.01, k=48, mat=None, parent=None):
    b = min(bevel, r * .5, h * .4)
    return lathe(name, [(r - b, -h / 2), (r - b * .3, -h / 2 + b * .3), (r, -h / 2 + b), (r, h / 2 - b), (r - b * .3, h / 2 - b * .3), (r - b, h / 2)], at, rot, k, mat, parent, sharp=50)

def tube(name, pts, r, mat=None, parent=None, k=16, res=12, cyclic=False):
    c = bpy.data.curves.new(name, "CURVE"); c.dimensions = "3D"; c.bevel_depth = r; c.bevel_resolution = 6; c.use_fill_caps = True; c.resolution_u = res
    s = c.splines.new("NURBS" if len(pts) > 2 else "POLY"); s.points.add(len(pts) - 1)
    for p, q in zip(s.points, pts): p.co = (*q, 1)
    if len(pts) > 2: s.use_endpoint_u = True; s.order_u = 3
    s.use_cyclic_u = cyclic
    o = bpy.data.objects.new(name, c); bpy.context.scene.collection.objects.link(o)
    if mat: c.materials.append(mat)
    if parent: o.parent = parent
    return o

def empty(name, at=(0, 0, 0), rot=(0, 0, 0), scale=1, parent=None):
    o = bpy.data.objects.new(name, None); bpy.context.scene.collection.objects.link(o); o.location = at; o.rotation_euler = [math.radians(r) for r in rot]
    o.scale = (scale,) * 3; o.parent = parent; return o

# ---- materials ------------------------------------------------------------------------------------------
class M:
    """A node material in few words."""
    def __init__(s, name):
        s.m = bpy.data.materials.new(name); s.m.use_nodes = True; s.nt = s.m.node_tree; s.nt.nodes.clear()
        s.out = s.n("ShaderNodeOutputMaterial"); s.b = s.n("ShaderNodeBsdfPrincipled"); s.link(s.b.outputs[0], s.out.inputs[0])
    def n(s, t, **k):
        x = s.nt.nodes.new(t)
        for a, b in k.items():
            if a.startswith("i_"): x.inputs[a[2:]].default_value = b
            else: setattr(x, a, b)
        return x
    def link(s, a, b): s.nt.links.new(a, b)
    def set(s, **k):
        names = dict(col="Base Color", rough="Roughness", metal="Metallic", coat="Coat Weight", coatr="Coat Roughness", trans="Transmission Weight", ior="IOR", em="Emission Color", ems="Emission Strength", sheen="Sheen Weight", sss="Subsurface Weight", alpha="Alpha", spec="Specular IOR Level", aniso="Anisotropic", normal="Normal", coatn="Coat Normal")
        for a, b in k.items():
            i = s.b.inputs[names[a]]
            if hasattr(b, "links"): s.link(b, i)
            else: i.default_value = b
        return s
    def coord(s, what="Object", scale=(1, 1, 1), rot=(0, 0, 0)):
        t = s.n("ShaderNodeTexCoord"); m = s.n("ShaderNodeMapping"); m.inputs["Scale"].default_value = scale; m.inputs["Rotation"].default_value = [math.radians(r) for r in rot]
        s.link(t.outputs[what], m.inputs[0]); return m.outputs[0]
    def noise(s, vec, scale=5, detail=6, rough=.55, dist=0):
        t = s.n("ShaderNodeTexNoise"); t.inputs["Scale"].default_value = scale; t.inputs["Detail"].default_value = detail; t.inputs["Roughness"].default_value = rough; t.inputs["Distortion"].default_value = dist
        s.link(vec, t.inputs["Vector"]); return t.outputs[0]
    def rng(s, f, a, b, lo=0, hi=1, smooth=False):
        r = s.n("ShaderNodeMapRange"); r.interpolation_type = "SMOOTHSTEP" if smooth else "LINEAR"
        for i, x in zip((1, 2, 3, 4), (a, b, lo, hi)): r.inputs[i].default_value = x
        s.link(f, r.inputs[0]); return r.outputs[0]
    def math(s, op, a, b=None, clamp=False):
        x = s.n("ShaderNodeMath"); x.operation = op; x.use_clamp = clamp
        for i, q in enumerate((a, b)):
            if q is None: continue
            if hasattr(q, "links"): s.link(q, x.inputs[i])
            else: x.inputs[i].default_value = q
        return x.outputs[0]
    def mix(s, f, a, b, mode="MIX"):
        x = s.n("ShaderNodeMix"); x.data_type = "RGBA"; x.blend_type = mode
        for q, i in ((f, 0), (a, 6), (b, 7)):
            if hasattr(q, "links"): s.link(q, x.inputs[i])
            else: x.inputs[i].default_value = q
        return x.outputs[2]
    def bump(s, h, strength=.3, dist=.02, normal=None):
        x = s.n("ShaderNodeBump"); x.inputs["Strength"].default_value = strength; x.inputs["Distance"].default_value = dist
        s.link(h, x.inputs["Height"])
        if normal: s.link(normal, x.inputs["Normal"])
        return x.outputs[0]
    def image(s, path, vec, ext="CLIP", data=False):
        t = s.n("ShaderNodeTexImage"); t.image = bpy.data.images.load(path, check_existing=True); t.extension = ext; t.interpolation = "Cubic"
        if data: t.image.colorspace_settings.name = "Non-Color"
        s.link(vec, t.inputs[0]); return t
    def edge(s, radius=.03):
        """0..1, high on sharp outer edges (bevel normal against true normal)"""
        g = s.n("ShaderNodeNewGeometry"); b = s.n("ShaderNodeBevel"); b.samples = 4; b.inputs[0].default_value = radius
        d = s.n("ShaderNodeVectorMath"); d.operation = "DOT_PRODUCT"; s.link(g.outputs["Normal"], d.inputs[0]); s.link(b.outputs[0], d.inputs[1])
        return s.math("SUBTRACT", 1, d.outputs["Value"])

def plain(name, col, rough=.5, metal=0, **k):
    return M(name).set(col=srgb(*col), rough=rough, metal=metal, **k).m

def glow(name, col, power):
    m = M(name); m.set(col=(0, 0, 0, 1), em=srgb(*col), ems=power); return m.m

def painted(name, col, under=(150, 146, 140), rough=.42, metal=.0, chips=.55, scale=6, radius=.02, coat=0, dirt=.35):
    """Paint with chips through to metal on the edges, uneven sheen and grime."""
    m = M(name); v = m.coord(); e = m.edge(radius); n = m.noise(v, scale * 3, 8, .65); big = m.noise(v, scale * .5, 5)
    chip = m.rng(m.math("ADD", m.math("MULTIPLY", e, 6), m.math("MULTIPLY", m.math("SUBTRACT", n, .5), 2.2)), 1.3 - chips, 1.45 - chips)
    c = m.mix(m.rng(big, .35, .7, 0, dirt), srgb(*col), tuple(x * .35 for x in srgb(*col)[:3]) + (1,))
    m.set(col=m.mix(chip, c, srgb(*under)), rough=m.math("ADD", m.rng(n, .3, .7, -.08, .12), rough), metal=m.rng(chip, 0, 1, metal, .9), coat=coat)
    m.set(normal=m.bump(m.math("SUBTRACT", m.math("MULTIPLY", n, .15), chip), .25, .006)); return m.m

def steel(name, col=(150, 152, 156), rough=.32, brush=(1, 60, 1), scratches=.6, tint=(90, 70, 50), rust=0):
    m = M(name); v = m.coord(scale=brush); n = m.noise(v, 4, 8, .7); w = m.noise(m.coord(), 2.5, 7, .6)
    c = m.mix(m.rng(w, .4, .75, 0, .6), srgb(*col), tuple(x * .4 for x in srgb(*col)[:3]) + (1,)); met = 1.0
    if rust:
        r = m.rng(m.noise(m.coord(), 5, 10, .7), .62 - rust * .2, .7 - rust * .1); c = m.mix(r, c, srgb(*tint)); met = m.rng(r, 0, 1, 1, .15)
    m.set(col=c, metal=met, rough=m.math("ADD", m.rng(n, .3, .7, -.1 * scratches, .16 * scratches), m.rng(w, .3, .8, rough - .06, rough + .14)))
    m.set(normal=m.bump(n, .12 * scratches, .003)); return m.m

def glass(name="glass", tint=(235, 242, 245), rough=.0, mixed=.75):
    """Thin glass: mostly see-through with a real reflection; no caustics to pay for."""
    m = M(name); t = m.n("ShaderNodeBsdfTransparent"); t.inputs[0].default_value = srgb(*tint)
    g = m.n("ShaderNodeBsdfGlossy"); g.inputs["Roughness"].default_value = rough
    f = m.n("ShaderNodeFresnel"); f.inputs[0].default_value = 1.55
    k = m.math("ADD", m.math("MULTIPLY", f.outputs[0], 1.0), 1 - mixed - .2, True); x = m.n("ShaderNodeMixShader")
    m.link(k, x.inputs[0]); m.link(t.outputs[0], x.inputs[1]); m.link(g.outputs[0], x.inputs[2]); m.link(x.outputs[0], m.out.inputs[0]); return m.m

# ---- light, camera, render ------------------------------------------------------------------------------
def light(kind, at, to, power, col, size=1, spot=40, blend_=.4, name="light", vol=1.0):
    l = bpy.data.lights.new(name, kind); l.energy = power; l.color = srgb(*col)[:3]
    if kind == "AREA":
        l.shape = "RECTANGLE"; l.size, l.size_y = size if isinstance(size, tuple) else (size, size)
    elif kind == "SPOT": l.spot_size = math.radians(spot); l.spot_blend = blend_; l.shadow_soft_size = size
    elif kind == "POINT": l.shadow_soft_size = size
    l.volume_factor = vol
    o = bpy.data.objects.new(name, l); bpy.context.scene.collection.objects.link(o); o.location = at
    o.rotation_euler = (Vector(to) - Vector(at)).to_track_quat("-Z", "Y").to_euler(); return o

def camera(at, to, lens, focus=None, fstop=2.8, roll=0, shift=(0, 0)):
    c = bpy.data.cameras.new("cam"); c.lens = lens; c.shift_x, c.shift_y = shift; c.clip_end = 5000; c.clip_start = .02
    o = bpy.data.objects.new("cam", c); bpy.context.scene.collection.objects.link(o); o.location = at
    q = (Vector(to) - Vector(at)).to_track_quat("-Z", "Y"); o.rotation_euler = (q @ Euler((0, 0, math.radians(roll))).to_quaternion()).to_euler()
    if focus is not None:
        c.dof.use_dof = True; c.dof.focus_distance = (Vector(focus) - Vector(at)).length if not isinstance(focus, (int, float)) else focus
        c.dof.aperture_fstop = fstop; c.dof.aperture_blades = 7
    bpy.context.scene.camera = o; return o

def haze(size, at, density, col=(255, 255, 255), aniso=.5, ramp=None):
    m = M("haze"); m.nt.nodes.remove(m.b); v = m.n("ShaderNodeVolumeScatter"); v.inputs["Color"].default_value = srgb(*col); v.inputs["Density"].default_value = density; v.inputs["Anisotropy"].default_value = aniso
    m.link(v.outputs[0], m.out.inputs["Volume"])
    if ramp:  # thicker near the floor
        g = m.n("ShaderNodeNewGeometry"); x = m.n("ShaderNodeSeparateXYZ"); m.link(g.outputs["Position"], x.inputs[0])
        n = m.noise(g.outputs["Position"], ramp[3], 3); m.link(m.math("MULTIPLY", m.rng(x.outputs[2], ramp[0], ramp[1], ramp[2], density), m.rng(n, .3, .7, .5, 1.5)), v.inputs["Density"])
    o = box("haze", size, at, bevel=0, mat=m.m); o.visible_shadow = False; return o

def world(col, strength):
    w = bpy.data.worlds.new("w"); bpy.context.scene.world = w; w.use_nodes = True
    b = [n for n in w.node_tree.nodes if n.type == "BACKGROUND"][0]; b.inputs[0].default_value = srgb(*col); b.inputs[1].default_value = strength

def render(path, w=1920, h=1080, samples=128, scale=100, exposure=0, look="AgX - Medium High Contrast", bounces=6, threads=3, transparent=False, vol=0, clamp=6):
    s = bpy.context.scene; r = s.render; r.engine = "CYCLES"; c = s.cycles; c.device = "CPU"; c.samples = samples; c.use_adaptive_sampling = True; c.adaptive_threshold = .035
    c.use_denoising = True; c.denoiser = "OPENIMAGEDENOISE"; c.denoising_input_passes = "RGB_ALBEDO_NORMAL"
    c.max_bounces = bounces; c.diffuse_bounces = 3; c.glossy_bounces = 4; c.transmission_bounces = 4; c.transparent_max_bounces = 12; c.volume_bounces = vol
    c.sample_clamp_indirect = clamp; c.caustics_reflective = False; c.caustics_refractive = False; c.blur_glossy = .5
    r.resolution_x, r.resolution_y, r.resolution_percentage = w, h, scale; r.threads_mode = "FIXED"; r.threads = threads
    r.film_transparent = transparent; r.image_settings.file_format = "PNG"; r.image_settings.color_mode = "RGBA" if transparent else "RGB"; r.image_settings.color_depth = "16"
    s.view_settings.view_transform = "AgX"
    try: s.view_settings.look = look
    except TypeError: print("no look", look)
    s.view_settings.exposure = exposure; r.filepath = path
    b = os.environ.get("MENU_BORDER")                                                      # "x0,y0,x1,y1" in pixels of 1920x1080, to redo one corner
    if b: q = [float(v) for v in b.split(",")]; r.use_border = True; r.use_crop_to_border = False; r.border_min_x, r.border_max_x, r.border_min_y, r.border_max_y = q[0] / 1920, q[2] / 1920, 1 - q[3] / 1080, 1 - q[1] / 1080
    import time; t = time.time(); bpy.ops.render.render(write_still=True); print("rendered", path, round(time.time() - t), "s", flush=True)

def stock(name, build):
    """Builds a model once, keeps it as a .blend in WORK, and appends it. Returns its top empty."""
    p = work(name + ".blend")
    if not os.path.exists(p):
        r = os.fork()
        if r == 0:
            bpy.ops.wm.read_factory_settings(use_empty=True); build(); bpy.ops.wm.save_as_mainfile(filepath=p, check_existing=False); os._exit(0)
        os.waitpid(r, 0)
    with bpy.data.libraries.load(p) as (a, b): b.objects = list(a.objects)
    top = None
    for o in b.objects:
        bpy.context.scene.collection.objects.link(o)
        if o.parent is None: top = o
    return top

def place(o, at, nose, up=(0, 0, 1), scale=1, bank=0):
    """Puts an aircraft (nose to -x) at a point, nose along a direction, rolled by bank degrees."""
    d = Vector(nose).normalized(); x = -d; z = Vector(up); y = z.cross(x).normalized(); z = x.cross(y)
    m = Matrix((x, y, z)).transposed().to_4x4()
    o.matrix_world = Matrix.Translation(at) @ m @ Matrix.Rotation(math.radians(bank), 4, "X") @ Matrix.Scale(scale, 4) @ Matrix.Translation((-5, 0, 0)); return o
