"""Duckball crowd strips, rendered in Blender (Cycles) from the game's own duck meshes.

  assets/textures/crowd_ducks_a.png     mixed crowd (the trailer's mostly-yellow mix), lower tier
  assets/textures/crowd_ducks_b.png     second mixed variant
  assets/textures/crowd_ducks_far.png   two ranks, denser: upper tier
  assets/textures/crowd_ducks_red.png   red team section (behind the red goal)
  assets/textures/crowd_ducks_blue.png  blue team section

Each is 1024 x 128 with a transparent background and tiles left to right, the same format as
crowd_row_a.png (one tile = Config.Stadium.CrowdStudsPerTileU x CrowdStripHeight studs), so the
Crowd controller draws them with the same strips: no extra parts or draw calls.

Run:  python3 tools/blender/env/crowd.py [assets_dir] [only_name]
"""
import math
import os
import random
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
ASSETS = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, '..', '..', '..', 'assets')
ONLY = sys.argv[2] if len(sys.argv) > 2 else None
MESHES = os.path.join(ASSETS, 'meshes')

TILE_W, TILE_H = 18.4, 2.3  # studs
W, H = 1024, 128
SS = 2

YELLOW = [(246, 214, 52), (240, 196, 40), (250, 224, 80)]
PALETTE = {  # colour -> weight (Config.Colors.Crowd / CrowdMix)
    (246, 214, 52): 0.40, (240, 196, 40): 0.15, (250, 140, 60): 0.11, (232, 88, 54): 0.08,
    (84, 120, 220): 0.11, (245, 240, 230): 0.05, (240, 150, 170): 0.03, (150, 108, 214): 0.07,
}
RED = {(232, 70, 50): 0.6, (250, 120, 60): 0.12, (246, 214, 52): 0.18, (245, 240, 230): 0.10}
BLUE = {(64, 112, 226): 0.6, (90, 170, 240): 0.12, (246, 214, 52): 0.18, (245, 240, 230): 0.10}


def lin(c):
    return tuple(((v / 255) ** 2.2) for v in c) + (1,)


def material(name, color, rough=0.32, emit=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = lin(color)
    b.inputs['Roughness'].default_value = rough
    return m


def load(name):
    bpy.ops.wm.obj_import(filepath=os.path.join(MESHES, name + '.obj'), forward_axis='NEGATIVE_Z', up_axis='Y')
    o = bpy.context.selected_objects[0]
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)  # the importer turns Y-up into an object rotation
    for p in o.data.polygons:
        p.use_smooth = True
    return o


def build(name, palette, count, seed, far=False):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rng = random.Random(seed)
    parts = {n: load(n) for n in ('DuckBody', 'DuckWings', 'DuckBeak', 'DuckEyeWhites', 'DuckPupils')}
    mats = {}
    beak = material('beak', (255, 140, 30))
    white = material('white', (250, 250, 248), 0.2)
    black = material('black', (20, 18, 20), 0.2)
    cols, weights = list(palette.keys()), list(palette.values())

    def duck(x, y, z, s, yaw, color, dim):
        c = tuple(int(v * dim) for v in color)
        if c not in mats:
            mats[c] = material('body', c)
        for n, src in parts.items():
            o = src.copy()
            o.data = src.data
            bpy.context.scene.collection.objects.link(o)
            o.location = (x, y, z)
            o.scale = (s, s, s)
            o.rotation_euler = (0, 0, yaw)
            o.active_material_index = 0
            slot_mat = mats[c] if n in ('DuckBody', 'DuckWings') else beak if n == 'DuckBeak' else white if n == 'DuckEyeWhites' else black
            if not o.material_slots:
                o.data.materials.append(None)
            o.material_slots[0].link = 'OBJECT'
            o.material_slots[0].material = slot_mat

    # the duck mesh: origin at its collision sphere centre, bottom at about -1.13, top 2.53
    def row(n, y, s, z0, dim, phase):
        step = TILE_W / n
        for i in range(n):
            x = -TILE_W / 2 + (i + phase) * step + rng.uniform(-0.12, 0.12) * step
            sc = s * rng.uniform(0.9, 1.08)
            z = z0 + 1.13 * sc + rng.uniform(0, 0.08)
            yaw = math.pi + math.radians(rng.uniform(-22, 22))  # the imported duck faces +Y; turn it to the camera
            color = rng.choices(cols, weights)[0]
            for dx in (-TILE_W, 0, TILE_W):  # wrap so the strip tiles
                duck(x + dx, y, z, sc, yaw, color, dim)

    if far:
        row(count, 1.3, 0.40, 0.62, 0.78, 0.5)  # back rank, higher and dimmer
        row(count, 0.0, 0.44, 0.08, 1.0, 0.0)
    else:
        row(count, 0.0, 0.52, 0.10, 1.0, 0.25)
    for src in parts.values():
        bpy.data.objects.remove(src)

    # seat rail along the bottom, like the old strips
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, -0.35, 0.06))
    rail = bpy.context.object
    rail.scale = (TILE_W * 3, 0.5, 0.2)
    rail.data.materials.append(material('rail', (176, 160, 134), 0.8))

    world = bpy.data.worlds.new('W')
    world.use_nodes = True
    bg = world.node_tree.nodes['Background']
    bg.inputs['Color'].default_value = (0.62, 0.70, 0.85, 1)  # cool sky fill
    bg.inputs['Strength'].default_value = 0.9
    bpy.context.scene.world = world
    sun = bpy.data.objects.new('Sun', bpy.data.lights.new('Sun', 'SUN'))
    sun.data.energy = 2.5
    sun.data.color = (1.0, 0.94, 0.84)
    sun.data.angle = math.radians(12)
    sun.rotation_euler = (math.radians(52), math.radians(-18), math.radians(-28))  # high, front-left
    bpy.context.scene.collection.objects.link(sun)

    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam'))
    cam.data.type = 'ORTHO'
    cam.data.ortho_scale = TILE_W
    pitch = math.radians(6)  # the crowd is seen from a little below
    cam.location = (0, -20 * math.cos(pitch), TILE_H / 2 - 20 * math.sin(pitch))
    cam.rotation_euler = (math.radians(90) + pitch, 0, 0)
    bpy.context.scene.collection.objects.link(cam)

    sc = bpy.context.scene
    sc.camera = cam
    sc.render.engine = 'CYCLES'
    sc.cycles.samples = 40
    sc.cycles.use_denoising = True
    sc.render.threads_mode = 'FIXED'
    sc.render.threads = 2
    sc.render.film_transparent = True
    sc.render.resolution_x, sc.render.resolution_y = W * SS, H * SS
    sc.render.image_settings.file_format = 'PNG'
    sc.render.image_settings.color_mode = 'RGBA'
    sc.view_settings.view_transform = 'Standard'
    out = os.path.join(ASSETS, 'textures', name)
    sc.render.filepath = out
    bpy.ops.render.render(write_still=True)
    from PIL import Image
    im = Image.open(out).convert('RGBA').resize((W, H), Image.LANCZOS)
    im.save(out, optimize=True)
    print('wrote', out)


JOBS = [
    ('crowd_ducks_a.png', PALETTE, 14, 101, False),
    ('crowd_ducks_b.png', PALETTE, 14, 202, False),
    ('crowd_ducks_far.png', PALETTE, 17, 303, True),
    ('crowd_ducks_red.png', RED, 14, 404, False),
    ('crowd_ducks_blue.png', BLUE, 14, 505, False),
]

for job in JOBS:
    if ONLY is None or job[0].startswith(ONLY):
        build(*job)
