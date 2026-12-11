"""Blender scene + materials + render for the duck options. Run: python3 scene.py <opt> <view> <colour> <out.png> [w h samples] [--acc]"""
import sys, os, math
import numpy as np
import bpy, bmesh
from mathutils import Vector
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import duckgeo as G
import options as O

CACHE = '/tmp/duck/cache'
FLOOR_Z = -1.21
WATER_Z = -0.42
os.makedirs(CACHE, exist_ok=True)

def srgb(c):
    return tuple(((x / 255.0) / 12.92 if x / 255.0 < 0.04045 else ((x / 255.0 + 0.055) / 1.055) ** 2.4) for x in c) + (1.0,)

BODY_COLOURS = {
    'yellow': (255, 214, 40), 'blue': (64, 150, 255), 'red': (255, 86, 78),
    'green': (120, 214, 90), 'pink': (255, 150, 200),
}

def new_mesh(name, V, F, smooth=True):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(map(float, v)) for v in V], [], [tuple(map(int, f)) for f in F])
    me.update()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    bm = bmesh.new(); bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me); bm.free()
    if smooth:
        for p in me.polygons: p.use_smooth = True
    return ob

def body_mesh(opt, res):
    P = O.params(opt)
    key = os.path.join(CACHE, f'{opt}_{res}.npz')
    src_m = max(os.path.getmtime(os.path.join(os.path.dirname(os.path.abspath(__file__)), f)) for f in ('duckgeo.py', 'options.py'))
    if os.path.exists(key) and os.path.getmtime(key) > src_m:
        z = np.load(key); return z['v'], z['f']
    d, lo, r = G.build_field(P, res)
    v, f = G.mesh_field(d, lo, r)
    np.savez(key, v=v, f=f)
    return v, f

def principled(name, col, rough=0.25, coat=0.0, spec=0.5):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = col
    b.inputs['Roughness'].default_value = rough
    b.inputs['Coat Weight'].default_value = coat
    b.inputs['Coat Roughness'].default_value = 0.1
    b.inputs['Specular IOR Level'].default_value = spec
    return m

def body_material(opt, colour):
    P = O.params(opt)
    col = srgb(BODY_COLOURS[colour])
    m = principled('Body', col, rough=0.24)
    nt = m.node_tree; b = nt.nodes['Principled BSDF']
    paint = O.paint_images(opt)       # dict: 'side': path, 'front': path, 'top': path (RGBA: R=light, G=warm)
    if not paint:
        return m
    tc = nt.nodes.new('ShaderNodeTexCoord'); geo = nt.nodes.new('ShaderNodeNewGeometry')
    sep = nt.nodes.new('ShaderNodeSeparateXYZ'); nt.links.new(tc.outputs['Object'], sep.inputs[0])
    nsep = nt.nodes.new('ShaderNodeSeparateXYZ'); nt.links.new(geo.outputs['Normal'], nsep.inputs[0])
    def lin(sock, lo, hi):
        n = nt.nodes.new('ShaderNodeMapRange'); n.inputs['From Min'].default_value = lo; n.inputs['From Max'].default_value = hi
        n.clamp = False
        nt.links.new(sock, n.inputs['Value']); return n.outputs['Result']
    def tex(path, u, v):
        comb = nt.nodes.new('ShaderNodeCombineXYZ'); nt.links.new(u, comb.inputs[0]); nt.links.new(v, comb.inputs[1])
        t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(path); t.image.colorspace_settings.name = 'Non-Color'
        t.extension = 'CLIP'; t.interpolation = 'Cubic'
        nt.links.new(comb.outputs[0], t.inputs['Vector'])
        s = nt.nodes.new('ShaderNodeSeparateColor'); nt.links.new(t.outputs['Color'], s.inputs[0]); return s
    def math(op, a, b=None, clamp=False):
        n = nt.nodes.new('ShaderNodeMath'); n.operation = op; n.use_clamp = clamp
        for i, x in enumerate((a, b)):
            if x is None: continue
            if isinstance(x, (int, float)): n.inputs[i].default_value = x
            else: nt.links.new(x, n.inputs[i])
        return n.outputs[0]
    (y0, y1), (z0, z1), (x0, x1) = O.PAINT_Y, O.PAINT_Z, O.PAINT_X
    def smooth(sock, lo, hi):
        n = nt.nodes.new('ShaderNodeMapRange'); n.interpolation_type = 'SMOOTHSTEP'
        n.inputs['From Min'].default_value = lo; n.inputs['From Max'].default_value = hi
        nt.links.new(sock, n.inputs['Value']); return n.outputs['Result']
    import paint as _paint
    wrap = _paint.PAINT_WRAP.get(opt, False)   # True: front map also covers the rump, tighter blends (for bands that go all the way round)
    w_side = smooth(math('ABSOLUTE', nsep.outputs['X']), *((0.12, 0.38) if wrap else (0.30, 0.62)))
    s = tex(paint['side'], lin(sep.outputs['Y'], y0, y1), lin(sep.outputs['Z'], z0, z1))
    light = math('MULTIPLY', s.outputs[0], w_side); warm = math('MULTIPLY', s.outputs[1], w_side)
    if 'front' in paint:
        f = tex(paint['front'], lin(sep.outputs['X'], x0, x1), lin(sep.outputs['Z'], z0, z1))
        wf = smooth(math('ABSOLUTE', nsep.outputs['Y']), 0.12, 0.38) if wrap else smooth(math('MULTIPLY', nsep.outputs['Y'], -1.0), 0.35, 0.75)
        light = math('MAXIMUM', light, math('MULTIPLY', f.outputs[0], wf)); warm = math('MAXIMUM', warm, math('MULTIPLY', f.outputs[1], wf))
    if 'top' in paint:
        f = tex(paint['top'], lin(sep.outputs['X'], x0, x1), lin(sep.outputs['Y'], y0, y1))
        wf = smooth(nsep.outputs['Z'], 0.45, 0.8)
        light = math('MAXIMUM', light, math('MULTIPLY', f.outputs[0], wf)); warm = math('MAXIMUM', warm, math('MULTIPLY', f.outputs[1], wf))
    lc, wc = O.paint_colours(BODY_COLOURS[colour])
    m1 = nt.nodes.new('ShaderNodeMix'); m1.data_type = 'RGBA'
    m1.inputs['A'].default_value = col; m1.inputs['B'].default_value = srgb(wc); nt.links.new(warm, m1.inputs['Factor'])
    m2 = nt.nodes.new('ShaderNodeMix'); m2.data_type = 'RGBA'
    nt.links.new(m1.outputs['Result'], m2.inputs['A']); m2.inputs['B'].default_value = srgb(lc); nt.links.new(light, m2.inputs['Factor'])
    nt.links.new(m2.outputs['Result'], b.inputs['Base Color'])
    return m

def iris_material():
    m = principled('Iris', srgb((170, 196, 216)), rough=0.15)
    return m

def build_duck(opt, colour, res=0.02, acc=False):
    P = O.params(opt); B = O.bill(opt)
    objs = []
    v, f = body_mesh(opt, res)
    body = new_mesh('Body', v, f); body.data.materials.append(body_material(opt, colour)); objs.append(body)
    if '--budget' in sys.argv:      # preview at the Roblox triangle budget (body + wings ~12k tris)
        md = body.modifiers.new('dec', 'DECIMATE'); md.ratio = 12000.0 / len(f)
    beak_col = srgb(O.BEAK); mouth_col = srgb(O.MOUTH)
    mb = principled('Beak', beak_col, rough=0.26); mm = principled('Mouth', mouth_col, rough=0.4)
    for which in ('upper', 'lower'):
        V, Q, inner = G.bill_part(B, which)
        ob = new_mesh('Bill_' + which, V, Q)
        ob.data.materials.append(mb); ob.data.materials.append(mm)
        if B['open'] > 1:
            for p, i in zip(ob.data.polygons, inner): p.material_index = 1 if i else 0
        objs.append(ob)
    if B['open'] > 6:
        # mouth back wall: dark pocket where the bills meet the head
        bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=1)
        ob = bpy.context.object; ob.name = 'Mouth'
        hx, hy, hz = B['hinge']
        ob.location = (0, hy - 0.26, hz - 0.02); ob.scale = (B['W'] * 0.80, 0.30, 0.24)
        ob.data.materials.append(mm); bpy.ops.object.shade_smooth(); objs.append(ob)
    # nostrils
    mn = principled('Nostril', srgb(O.NOSTRIL), rough=0.4)
    for sgn in (-1, 1):
        u = 0.50; yv = -u * B['L']; x = sgn * 0.14
        zz = G.upper_rim_z(B, u) + float(G.upper_arch(B, u, x / (B['W'] * 0.95))) + B['T_up'] * 0.5
        a = math.radians(B['pitch']); y2 = yv * math.cos(a) - zz * math.sin(a); z2 = zz * math.cos(a) + yv * math.sin(a)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=8, radius=1)
        ob = bpy.context.object; ob.name = 'Nostril'
        ob.location = (x + B['hinge'][0], y2 + B['hinge'][1], z2 + B['hinge'][2] - 0.012)
        ob.scale = (0.030, 0.050, 0.022); ob.rotation_euler = (0, 0, sgn * 0.35)
        ob.data.materials.append(mn); bpy.ops.object.shade_smooth(); objs.append(ob)
    # eyes
    mw = principled('Sclera', srgb((250, 250, 248)), rough=0.12)
    mi = iris_material(); mp = principled('Pupil', srgb((14, 14, 20)), rough=0.1)
    mr = principled('IrisRing', srgb((120, 150, 176)), rough=0.15)
    ms = bpy.data.materials.new('Shine'); ms.use_nodes = True
    nt = ms.node_tree; nt.nodes.clear(); e = nt.nodes.new('ShaderNodeEmission'); e.inputs[1].default_value = 1.6
    o = nt.nodes.new('ShaderNodeOutputMaterial'); nt.links.new(e.outputs[0], o.inputs[0])
    for sgn in (-1, 1):
        c, d, r = G.eye_frame(P, sgn)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=24, radius=r, location=tuple(c))
        ob = bpy.context.object; ob.name = 'EyeWhite'; ob.data.materials.append(mw); bpy.ops.object.shade_smooth(); objs.append(ob)
        fwd = np.array([0, -1.0, 0]); gz = G.unit(d * P.get('gaze_out', 0.62) + fwd * (1 - P.get('gaze_out', 0.62)) + np.array([0, 0, P.get('gaze_up', 0.0)]))
        ia, pa = P.get('iris_ang', 40), P.get('pupil_ang', 24)
        for nm, rr, ang, mat in (('IrisRing', r + 0.003, ia, mr), ('Iris', r + 0.006, ia - 1.6, mi), ('Pupil', r + 0.009, pa, mp)):
            V, F = G.cap(c, gz, rr, ang); ob = new_mesh(nm, V, F); ob.data.materials.append(mat); objs.append(ob)
        up = np.array([0, 0, 1.0]); sd = np.array([sgn * 1.0, 0, 0])
        hd = G.unit(gz + 0.42 * up - 0.30 * fwd * 0 + 0.30 * np.array([-0.55, -0.3, 0]))  # same side on both eyes (single key light)
        V, F = G.cap(c, hd, r + 0.012, P.get('shine_ang', 8.5), nr=5, ns=24); ob = new_mesh('Shine', V, F); ob.data.materials.append(ms); objs.append(ob)
    if acc:
        import accessories as A
        objs += A.build(P)
    return objs

def setup_scene(view, w, h, samples, backdrop='studio'):
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = samples
    sc.cycles.use_denoising = True; sc.cycles.denoiser = 'OPENIMAGEDENOISE'
    sc.render.threads_mode = 'FIXED'; sc.render.threads = 3
    sc.render.resolution_x = w; sc.render.resolution_y = h; sc.render.resolution_percentage = 100
    sc.view_settings.view_transform = 'Standard'; sc.view_settings.look = 'None'
    sc.cycles.max_bounces = 5; sc.cycles.glossy_bounces = 3; sc.cycles.transparent_max_bounces = 8
    world = bpy.data.worlds.new('W'); sc.world = world; world.use_nodes = True
    nt = world.node_tree; bg = nt.nodes['Background']
    # soft sky-like gradient: brighter above, like an overcast HDRI
    tc = nt.nodes.new('ShaderNodeTexCoord'); sp = nt.nodes.new('ShaderNodeSeparateXYZ'); nt.links.new(tc.outputs['Generated'], sp.inputs[0])
    ramp = nt.nodes.new('ShaderNodeValToRGB'); nt.links.new(sp.outputs['Z'], ramp.inputs[0])
    ramp.color_ramp.elements[0].position = 0.35; ramp.color_ramp.elements[0].color = (0.55, 0.62, 0.66, 1)
    ramp.color_ramp.elements[1].position = 0.85; ramp.color_ramp.elements[1].color = (0.95, 0.98, 1.0, 1)
    nt.links.new(ramp.outputs[0], bg.inputs[0]); bg.inputs[1].default_value = 0.55
    water = '--water' in sys.argv
    if water:
        # teal pool: opaque glossy plane with small waves and ripple rings round the duck (simple, Roblox-like)
        bg.inputs[1].default_value = 0.9
        ramp.color_ramp.elements[0].position = 0.48; ramp.color_ramp.elements[0].color = (0.62, 0.80, 0.86, 1)
        ramp.color_ramp.elements[1].position = 0.75; ramp.color_ramp.elements[1].color = (0.30, 0.58, 0.86, 1)
        bpy.ops.mesh.primitive_plane_add(size=400, location=(0, 0, WATER_Z))
        wp = bpy.context.object; m = principled('Water', srgb((0, 150, 136)), rough=0.08, spec=0.35); wp.data.materials.append(m)
        wt = m.node_tree; pb = wt.nodes['Principled BSDF']
        tcw = wt.nodes.new('ShaderNodeTexCoord')
        n1 = wt.nodes.new('ShaderNodeTexNoise'); n1.inputs['Scale'].default_value = 0.55; n1.inputs['Detail'].default_value = 3.0
        wt.links.new(tcw.outputs['Object'], n1.inputs['Vector'])
        wv = wt.nodes.new('ShaderNodeTexWave'); wv.wave_type = 'RINGS'; wv.rings_direction = 'SPHERICAL'
        wv.inputs['Scale'].default_value = 0.55; wv.inputs['Distortion'].default_value = 1.2
        wt.links.new(tcw.outputs['Object'], wv.inputs['Vector'])
        ln = wt.nodes.new('ShaderNodeVectorMath'); ln.operation = 'LENGTH'; wt.links.new(tcw.outputs['Object'], ln.inputs[0])
        fall = wt.nodes.new('ShaderNodeMapRange'); fall.inputs['From Min'].default_value = 2.0; fall.inputs['From Max'].default_value = 9.0
        fall.inputs['To Min'].default_value = 0.5; fall.inputs['To Max'].default_value = 0.0; wt.links.new(ln.outputs['Value'], fall.inputs['Value'])
        mul = wt.nodes.new('ShaderNodeMath'); mul.operation = 'MULTIPLY'; wt.links.new(wv.outputs['Fac'], mul.inputs[0]); wt.links.new(fall.outputs['Result'], mul.inputs[1])
        add = wt.nodes.new('ShaderNodeMath'); add.operation = 'ADD'; wt.links.new(n1.outputs['Fac'], add.inputs[0]); wt.links.new(mul.outputs[0], add.inputs[1])
        bmp = wt.nodes.new('ShaderNodeBump'); bmp.inputs['Strength'].default_value = 0.35; bmp.inputs['Distance'].default_value = 0.5
        wt.links.new(add.outputs[0], bmp.inputs['Height']); wt.links.new(bmp.outputs['Normal'], pb.inputs['Normal'])
    else:
        sc.render.film_transparent = True
        bpy.ops.mesh.primitive_plane_add(size=200, location=(0, 0, FLOOR_Z))
        fl = bpy.context.object; fl.is_shadow_catcher = True
        fl.data.materials.append(principled('Floor', srgb((176, 214, 222)), rough=0.6, spec=0.2))
    def area(name, loc, size, energy, col=(1, 1, 1)):
        l = bpy.data.lights.new(name, 'AREA'); l.size = size; l.energy = energy; l.color = col
        o = bpy.data.objects.new(name, l); sc.collection.objects.link(o); o.location = loc
        d = Vector((0, 0, 0.6)) - Vector(loc); o.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler(); return o
    cam = bpy.data.cameras.new('Cam'); co = bpy.data.objects.new('Cam', cam); sc.collection.objects.link(co); sc.camera = co
    cam.lens = 60 if '--tight' in sys.argv else (43 if view == 'heroacc' else 50)
    views = {
        'hero': ((-7.9, -7.2, 2.9), (0.0, -0.15, 0.47)),
        'heroacc': ((-7.9, -7.2, 2.9), (0.0, -0.15, 0.95)),
        'side': ((-11.5, -0.2, 1.3), (0, -0.2, 0.67)),
        'front': ((0, -11.5, 1.6), (0, 0, 0.62)),
        'back': ((5.5, 9.0, 3.6), (0, 0, 0.62)),
        'face': ((-3.0, -6.2, 2.6), (0.0, -1.2, 1.45)),
        'top': ((-2, -3.0, 11), (0, 0, 0.6)),
    }
    loc, tgt = views[view]
    co.location = loc; co.rotation_euler = (Vector(tgt) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
    if view == 'side':   # rotate the lights with the camera so the lit side faces us
        area('Key', (-7, -5, 7), 6, 700, (1, 0.97, 0.92)); area('Fill', (-4, 7, 2.5), 8, 150, (0.9, 0.95, 1)); area('Rim', (6, 4, 6), 4, 450)
    elif view == 'back':
        area('Key', (7, 3, 7), 6, 700, (1, 0.97, 0.92)); area('Fill', (-5, 6, 2.5), 8, 150, (0.9, 0.95, 1)); area('Rim', (-5, -6, 6), 4, 450)
    else:
        area('Key', (-6.5, -5.5, 7.5), 6, 700, (1, 0.97, 0.92)); area('Fill', (6, -6, 2.5), 8, 140, (0.9, 0.95, 1)); area('Rim', (4.5, 6.5, 6), 4, 480)
    return sc

def main():
    a = [x for x in sys.argv[1:] if not x.startswith('--')]
    opt, view, colour, out = a[0], a[1], a[2], a[3]
    w, h, smp = (int(a[4]), int(a[5]), int(a[6])) if len(a) > 6 else (960, 540, 40)
    res = 0.03 if '--draft' in sys.argv else 0.016
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = setup_scene(view, w, h, smp)
    build_duck(opt, colour, res=res, acc='--acc' in sys.argv)
    sc.render.filepath = out; sc.render.image_settings.file_format = 'PNG'
    bpy.ops.render.render(write_still=True)
    if '--water' in sys.argv: return
    from PIL import Image
    im = Image.open(out).convert('RGBA')
    top, bot = np.array([150, 200, 214.0]), np.array([206, 232, 236.0])
    t = np.linspace(0, 1, im.height)[:, None, None]
    g = np.broadcast_to(top * (1 - t) + bot * t, (im.height, im.width, 3)).astype(np.uint8)
    bgim = Image.fromarray(g, 'RGB').convert('RGBA'); bgim.alpha_composite(im); bgim.convert('RGB').save(out)

if __name__ == '__main__':
    main()
