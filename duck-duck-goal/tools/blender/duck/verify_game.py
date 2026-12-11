"""Honest check of the game export: import the EXPORTED OBJ pieces + baked maps, assemble as the game does
(part colour, overlaid by the colour map's alpha; normal + roughness maps on the body only; every other
piece a plain colour), light with one sun + flat ambient, render.

    python3 verify_game.py <view> <body r,g,b> <out.png> [w h samples] [--hats] [--blink] [--nomaps]
"""
import os, sys, math
import numpy as np
import bpy
from mathutils import Vector
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..', '..'))
MESH = os.path.join(ROOT, 'assets', 'meshes'); TEX = os.path.join(ROOT, 'assets', 'textures', 'pbr')

def lin(c): return tuple(((x / 255) / 12.92 if x / 255 < 0.04045 else ((x / 255 + 0.055) / 1.055) ** 2.4) for x in c) + (1.0,)

def plain(name, rgb, rough=0.3, emit=False, alpha=1.0):
    m = bpy.data.materials.new(name); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = lin(rgb); b.inputs['Roughness'].default_value = rough
    if emit:
        b.inputs['Emission Color'].default_value = (1, 1, 1, 1); b.inputs['Emission Strength'].default_value = 1.5
    if alpha < 1: b.inputs['Alpha'].default_value = alpha
    return m

def body_mat(rgb, maps=True):
    m = plain('Body', rgb, 0.26); nt = m.node_tree; b = nt.nodes['Principled BSDF']
    if not maps: return m
    def img(n, cs):
        t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(os.path.join(TEX, n)); t.image.colorspace_settings.name = cs; return t
    c = img('Duck3Body_Color.png', 'sRGB'); nrm = img('Duck3Body_Normal.png', 'Non-Color'); r = img('Duck3Body_Roughness.png', 'Non-Color')
    mix = nt.nodes.new('ShaderNodeMix'); mix.data_type = 'RGBA'; mix.inputs['A'].default_value = lin(rgb)
    nt.links.new(c.outputs['Color'], mix.inputs['B']); nt.links.new(c.outputs['Alpha'], mix.inputs['Factor'])   # AlphaMode Overlay
    nt.links.new(mix.outputs['Result'], b.inputs['Base Color'])
    nm = nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(nrm.outputs['Color'], nm.inputs['Color']); nt.links.new(nm.outputs['Normal'], b.inputs['Normal'])
    nt.links.new(r.outputs['Color'], b.inputs['Roughness'])
    return m

def load(name):
    before = set(bpy.data.objects)
    bpy.ops.wm.obj_import(filepath=os.path.join(MESH, name + '.obj'), forward_axis='NEGATIVE_Z', up_axis='Y')
    ob = [o for o in bpy.data.objects if o not in before][0]
    ob.data.materials.clear(); return ob

def darker(c, k): return tuple(int(x * k) for x in c)

def main():
    a = [x for x in sys.argv[1:] if not x.startswith('--')]
    view, rgb, out = a[0], tuple(int(x) for x in a[1].split(',')), a[2]
    w, h, smp = (int(a[3]), int(a[4]), int(a[5])) if len(a) > 5 else (960, 600, 48)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = smp
    sc.cycles.use_denoising = True; sc.render.threads_mode = 'FIXED'; sc.render.threads = 3
    sc.render.resolution_x = w; sc.render.resolution_y = h; sc.view_settings.view_transform = 'Standard'
    world = bpy.data.worlds.new('W'); sc.world = world; world.use_nodes = True
    bg = world.node_tree.nodes['Background']; bg.inputs[0].default_value = (0.62, 0.74, 0.86, 1); bg.inputs[1].default_value = 0.75   # flat ambient
    sun = bpy.data.lights.new('Sun', 'SUN'); sun.energy = 3.2; sun.angle = math.radians(3)
    so = bpy.data.objects.new('Sun', sun); sc.collection.objects.link(so); so.rotation_euler = (math.radians(48), 0, math.radians(-150))
    bpy.ops.mesh.primitive_plane_add(size=200, location=(0, 0, -1.21)); bpy.context.object.data.materials.append(plain('Floor', (120, 196, 196), 0.7))
    BEAK = (255, 140, 30)
    cols = {'Duck3Body': None, 'Duck3Wings': rgb, 'Duck3BeakUpper': BEAK, 'Duck3BeakLower': darker(BEAK, 0.92), 'Duck3Mouth': (176, 46, 30),
            'Duck3EyeWhites': (250, 250, 248), 'Duck3Iris': (170, 196, 216), 'Duck3Pupils': (12, 12, 16), 'Duck3EyeShine': (255, 255, 255)}
    if '--hats' in sys.argv:
        cols.update({'Hat3Mohawk': (196, 150, 238), 'Hat3GogglesStrap': (246, 150, 190), 'Hat3GogglesLenses': (220, 240, 255)})
    for name, c in cols.items():
        ob = load(name)
        if name == 'Duck3Body': ob.data.materials.append(body_mat(rgb, '--nomaps' not in sys.argv))
        elif name == 'Duck3EyeShine': ob.data.materials.append(plain(name, c, 0.2, emit=True))
        elif name == 'Hat3GogglesLenses': ob.data.materials.append(plain(name, c, 0.05, alpha=0.28))
        else: ob.data.materials.append(plain(name, c, 0.3))
        if '--blink' in sys.argv and name in ('Duck3EyeWhites', 'Duck3Iris', 'Duck3Pupils', 'Duck3EyeShine'):
            # Expressions: SpecialMesh.Scale Y * 0.12 about the piece's bounds centre
            ys = [v.co.y for v in ob.data.vertices]; cy = (min(ys) + max(ys)) / 2      # mesh coords are game coords (Y up)
            for v in ob.data.vertices: v.co.y = cy + (v.co.y - cy) * 0.12
    cam = bpy.data.cameras.new('Cam'); co = bpy.data.objects.new('Cam', cam); sc.collection.objects.link(co); sc.camera = co
    # after import the duck faces +Y (game -Z)
    views = {'hero': ((7.9, 7.2, 2.9), (0, 0.15, 0.47 if '--hats' not in sys.argv else 0.95), 50 if '--hats' not in sys.argv else 43),
             'face': ((3.0, 6.2, 2.6), (0, 1.2, 1.45), 50), 'side': ((11.5, 0.2, 1.3), (0, 0.2, 0.67), 50),
             'back': ((-5.5, -9.0, 3.6), (0, 0, 0.62), 50), 'front': ((0, 11.5, 1.6), (0, 0, 0.62), 50)}
    loc, tgt, lens = views[view]; cam.lens = lens
    co.location = loc; co.rotation_euler = (Vector(tgt) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = out; sc.render.image_settings.file_format = 'PNG'
    bpy.ops.render.render(write_still=True)

if __name__ == '__main__':
    main()
