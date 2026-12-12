"""Renders every Plant Pal (species x rarity, plus the "not found yet" shape) from the
monster meshes, with the same colours PalView.luau gives them in game.
Usage: python3 tools/blender/render_pals.py <out_dir> [size] [only_species]
Needs `pip install bpy`. Preview art only: the game draws pals live in ViewportFrames."""
import math, os, sys
import bpy
from mathutils import Vector

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = sys.argv[1]
SIZE = int(sys.argv[2]) if len(sys.argv) > 2 else 256
ONLY = sys.argv[3] if len(sys.argv) > 3 and sys.argv[3] != "all" else None
FRIENDLY = len(sys.argv) > 4 and sys.argv[4] == "friendly"  # round eyes and a smile instead of the monster's face

def rgb(r, g, b):
    return tuple(((c / 255) ** 2.2) for c in (r, g, b)) + (1,)

# Config.Monsters.Roster order = Config.ZoneThemes order (Model, Main, Accent)
SPECIES = [
    ("Bramble", rgb(70, 160, 84), rgb(236, 190, 90)),
    ("Lilac", rgb(212, 150, 205), rgb(240, 180, 220)),
    ("Wheatling", rgb(228, 160, 60), rgb(245, 200, 110)),
    ("Prickles", rgb(88, 163, 145), rgb(214, 91, 108)),
    ("Sniffles", rgb(236, 196, 168), rgb(120, 190, 90)),
    ("CattailKid", rgb(190, 200, 150), rgb(150, 170, 110)),
    ("Gemmy", rgb(58, 42, 85), rgb(170, 100, 255)),
    ("PeaPod", rgb(222, 178, 120), rgb(250, 120, 160)),
    ("Bouncy", rgb(214, 56, 48), rgb(250, 240, 225)),
    ("Chilly", rgb(222, 218, 245), rgb(160, 150, 230)),
]
RARITY = [("Common", rgb(220, 220, 230)), ("Rare", rgb(90, 180, 255)), ("Epic", rgb(200, 110, 255)), ("Golden", rgb(255, 205, 60))]
WHITE, DARK, UNKNOWN = rgb(255, 255, 255), rgb(30, 22, 34), rgb(44, 46, 66)

def lerp(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3)) + (1,)

def material(name, color, rough=0.45, emit=0.0, metal=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = color
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if emit > 0:
        b.inputs["Emission Color"].default_value = color
        b.inputs["Emission Strength"].default_value = emit
    return m

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.samples = 48
scene.cycles.use_denoising = True
scene.render.film_transparent = True
scene.render.resolution_x = scene.render.resolution_y = SIZE
scene.view_settings.view_transform = "Standard"
world = bpy.data.worlds.new("w")
world.use_nodes = True
world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.75, 0.8, 1, 1)
world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.55
scene.world = world

bpy.ops.wm.obj_import(filepath=os.path.join(ROOT, "assets", "meshes", "AxeThroughMonsters.obj"))
objects = {o.name: o for o in bpy.data.objects if o.type == "MESH"}
for o in objects.values():
    o.hide_render = True
    for p in o.data.polygons:
        p.use_smooth = True

def light(name, kind, loc, energy, color=(1, 1, 1), size=4):
    d = bpy.data.lights.new(name, kind)
    d.energy = energy
    d.color = color
    if kind == "AREA":
        d.size = size
    o = bpy.data.objects.new(name, d)
    o.location = loc
    scene.collection.objects.link(o)
    return o

target = bpy.data.objects.new("target", None)
scene.collection.objects.link(target)
def aim(o):
    c = o.constraints.new("TRACK_TO")
    c.target = target
# the face looks toward +Y after import (OBJ -Z forward)
aim(light("key", "AREA", (4, 7, 8), 900, (1, 0.97, 0.9), 5))
aim(light("fill", "AREA", (-7, 5, 3), 250, (0.8, 0.88, 1), 6))
aim(light("rim", "AREA", (-3, -7, 7), 700, (1, 1, 1), 3))
cam_data = bpy.data.cameras.new("cam")
cam_data.lens = 85
cam = bpy.data.objects.new("cam", cam_data)
scene.collection.objects.link(cam)
scene.camera = cam
aim(cam)

def bounds(o):
    lo, hi = Vector((1e9,) * 3), Vector((-1e9,) * 3)
    for corner in o.bound_box:
        w = o.matrix_world @ Vector(corner)
        lo = Vector(map(min, lo, w))
        hi = Vector(map(max, hi, w))
    return lo, hi

def ball(loc, radius, mat, scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=radius, location=loc, segments=32, ring_count=16)
    o = bpy.context.object
    o.scale = scale
    bpy.ops.object.shade_smooth()
    o.data.materials.append(mat)
    return o

def friendly_face(parts, known):
    """Round, wide-set eyes with big pupils and a smile, placed where the monster's face is."""
    made = []
    elo, ehi = bounds(parts["Eyes"])
    mlo, mhi = bounds(parts["Mouth"])
    w, h = ehi.x - elo.x, ehi.z - elo.z
    cx, cz = (elo.x + ehi.x) / 2, (elo.z + ehi.z) / 2
    r = min(h * 0.5, w * 0.26)
    white = material("fw", WHITE if known else UNKNOWN, 0.25)
    dark = material("fd", DARK if known else UNKNOWN, 0.2)
    shine = material("fs", WHITE if known else UNKNOWN, 0.2, 3.0 if known else 0)
    for side in (-1, 1):
        ex = cx + side * w * 0.25
        ey = ehi.y - r * 0.8
        made.append(ball((ex, ey, cz), r, white))
        made.append(ball((ex - side * r * 0.12, ey + r * 0.55, cz - r * 0.05), r * 0.62, dark, (1, 0.75, 1)))
        made.append(ball((ex - side * r * 0.12 + r * 0.2, ey + r * 1.0, cz + r * 0.25), r * 0.16, shine))
    # smile: the lower half of a ring facing forward
    mr = max(w * 0.17, 0.12)
    bpy.ops.mesh.primitive_torus_add(major_radius=mr, minor_radius=mr * 0.2, major_segments=32, minor_segments=10,
        location=(cx, mhi.y + mr * 0.05, (mlo.z + mhi.z) / 2 + mr * 0.45), rotation=(math.pi / 2, 0, 0))
    smile = bpy.context.object
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(smile.data)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.y > -mr * 0.15], context="VERTS")
    bm.to_mesh(smile.data)
    bm.free()
    bpy.ops.object.shade_smooth()
    smile.data.materials.append(dark)
    made.append(smile)
    return made

def render(species, rarity, known, path):
    name, main, accent = species
    parts = {s: objects.get(name + s) for s in ("Body", "Accent", "Eyes", "Pupils", "Mouth")}
    body, acc = main, accent
    body_rough, body_metal, acc_emit = 0.45, 0.0, 0.0
    if not known:
        colors = {k: UNKNOWN for k in parts}
    else:
        if rarity == 1:
            acc = lerp(accent, RARITY[1][1], 0.6)
        elif rarity == 2:
            body, acc, acc_emit = lerp(main, RARITY[2][1], 0.45), RARITY[2][1], 1.2
        elif rarity == 3:
            body, acc, acc_emit = rgb(255, 205, 60), rgb(255, 150, 30), 0.35
            body_rough, body_metal = 0.22, 0.6
        colors = {"Body": body, "Accent": acc, "Eyes": WHITE, "Pupils": DARK, "Mouth": DARK}
    lo, hi = Vector((1e9,) * 3), Vector((-1e9,) * 3)
    for key, o in parts.items():
        if not o:
            continue
        o.hide_render = False
        o.data.materials.clear()
        o.data.materials.append(material(key, colors[key],
            body_rough if key == "Body" else 0.4, acc_emit if key == "Accent" and known else 0, body_metal if key == "Body" and known else 0))
        for corner in o.bound_box:
            w = o.matrix_world @ Vector(corner)
            lo = Vector(map(min, lo, w))
            hi = Vector(map(max, hi, w))
    mid = (lo + hi) / 2
    span = max((hi - lo).x, (hi - lo).z, (hi - lo).y * 0.8)
    target.location = mid
    dist = span * 2.7
    cam.location = mid + Vector((math.sin(0.5) * dist, math.cos(0.5) * dist, dist * 0.28))
    extra = []
    if FRIENDLY and parts["Eyes"] and parts["Mouth"]:
        extra = friendly_face(parts, known)
        for key in ("Eyes", "Pupils", "Mouth"):
            if parts[key]:
                parts[key].hide_render = True
    scene.render.filepath = path
    bpy.context.view_layer.update()
    bpy.ops.render.render(write_still=True)
    for o in parts.values():
        if o:
            o.hide_render = True
    for o in extra:
        bpy.data.objects.remove(o, do_unlink=True)

os.makedirs(OUT, exist_ok=True)
for si, sp in enumerate(SPECIES):
    if ONLY and sp[0] != ONLY:
        continue
    for ri in range(4):
        render(sp, ri, True, os.path.join(OUT, f"{si + 1}_{ri + 1}.png"))
    render(sp, 0, False, os.path.join(OUT, f"{si + 1}_unknown.png"))
