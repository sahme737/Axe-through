"""Duckball desert mountain ring: one low-poly, smooth-shaded mesh with a colour texture.

  assets/meshes/MountainRing.obj        ring of desert mountains round the stadium (about 4.6k tris)
  assets/textures/mountain_ring.png     its colour map, 1024 px (strata, crags, soft shade)

The mesh is authored at 1/10 scale (1 unit = 10 studs; Roblox rescales imports wider than 2048
studs), Y up, base at y = 0, centred on the pool. ArenaBuilder places it on the desert floor and
sets its Size to 10x the mesh size (Config.Stadium.MountainRing). The ring is split into four
quarter strips in UV space so a 1024 texture gives about 1 texel per stud near the crest line.

The texture is computed from the same height field at far higher detail than the mesh, so the
crags and gullies read even though the silhouette is low-poly. No sun direction is baked in
(only slope and hollow shading), so it works for any time of day.

Run:           python3 tools/blender/env/mountains.py [assets_dir]
Preview too:   python3 tools/blender/env/mountains.py [assets_dir] <preview.png>   (needs bpy)
"""
import os
import sys
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ASSETS = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, '..', '..', '..', 'assets')
PREVIEW = sys.argv[2] if len(sys.argv) > 2 else None

SCALE = 0.1  # mesh units per stud
R_IN, R_OUT = 420.0, 1010.0  # studs from the pool centre
PEAK = 430.0  # tallest crest, studs (the stand roof hides anything under about 27 degrees from the pool)
SEG_A, SEG_R = 128, 18  # 128 * 18 * 2 = 4608 triangles
TEX = 1024
QUARTERS = 4


def _hash(ix, iy, seed):
    h = (ix.astype(np.int64) * 374761393 + iy.astype(np.int64) * 668265263 + seed * 97531) & 0xFFFFFFFF
    h = (h ^ (h >> 13)) * 1274126177 & 0xFFFFFFFF
    return (h ^ (h >> 16)) & 0xFFFFFFFF


def perlin(x, y, px, seed):
    """Gradient noise, periodic in x every px cells."""
    x0 = np.floor(x)
    y0 = np.floor(y)
    fx = x - x0
    fy = y - y0
    ix = x0.astype(np.int64)
    iy = y0.astype(np.int64)

    def grad(dx, dy):
        h = _hash((ix + dx) % px, iy + dy, seed)
        ang = h.astype(np.float64) * (2 * np.pi / 4294967296.0)
        return np.cos(ang) * (fx - dx) + np.sin(ang) * (fy - dy)

    u = fx * fx * fx * (fx * (fx * 6 - 15) + 10)
    v = fy * fy * fy * (fy * (fy * 6 - 15) + 10)
    a = grad(0, 0) * (1 - u) + grad(1, 0) * u
    b = grad(0, 1) * (1 - u) + grad(1, 1) * u
    return (a * (1 - v) + b * v) * 1.41


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def height(a, t, octaves=7):
    """Height in studs at angle fraction a (0..1 round the ring) and radial fraction t (0..1)."""
    # which stretches of the ring carry a mountain, and how tall (distinct massifs with gaps)
    massif = perlin(a * 13, np.zeros_like(a) + 0.3, 13, 5) * 0.9 + perlin(a * 26, np.zeros_like(a) + 4.1, 26, 6) * 0.4
    tall = 0.34 + 0.66 * smooth(-0.4, 0.4, massif)
    # the crest wanders in and out
    crest = 0.48 + perlin(a * 6, np.zeros_like(a) + 9.9, 6, 7) * 0.16
    env_in = smooth(0.0, 1.0, t / np.maximum(crest, 1e-3))
    env_out = smooth(0.0, 1.0, (1 - t) / np.maximum(1 - crest, 1e-3))
    env = (env_in * env_out) ** 0.9
    # ridged noise: sharp crests and gullies running down the slopes
    total = np.zeros_like(a)
    amp, norm = 1.0, 0.0
    fa, fr = 20, 2.6
    for o in range(octaves):
        n = 1 - np.abs(perlin(a * fa, t * fr + o * 3.7, fa, 11 + o))
        total += amp * n * n
        norm += amp
        amp *= 0.5
        fa *= 2
        fr *= 2
    ridged = total / norm
    return PEAK * env * tall * (0.2 + 0.8 * ridged ** 1.25)


def polar(a, t):
    r = R_IN + (R_OUT - R_IN) * t
    ang = a * 2 * np.pi
    return r * np.cos(ang), r * np.sin(ang)


def build_mesh():
    verts, uvs, faces = [], [], []
    per = SEG_A // QUARTERS
    for q in range(QUARTERS):
        base = len(verts)
        for i in range(per + 1):
            a = (q * per + i) / SEG_A
            for j in range(SEG_R + 1):
                t = j / SEG_R
                h = float(height(np.array([a]), np.array([t]), 5)[0])
                x, z = polar(a, t)
                verts.append((x * SCALE, h * SCALE, z * SCALE))
                # quarter strips stacked up the texture, half a texel in from each strip's edges
                pad = 1.5 / TEX
                u = pad + (i / per) * (1 - 2 * pad)
                v = (q + pad * QUARTERS + t * (1 - 2 * pad * QUARTERS)) / QUARTERS
                uvs.append((u, v))
        for i in range(per):
            for j in range(SEG_R):
                p00 = base + i * (SEG_R + 1) + j
                p01 = p00 + 1
                p10 = p00 + (SEG_R + 1)
                p11 = p10 + 1
                # counter-clockwise seen from above (+Y)
                faces.append((p00, p01, p11))
                faces.append((p00, p11, p10))
    v = np.array(verts)
    f = np.array(faces)
    # smooth normals, shared across the quarter joins (by position)
    nrm = np.zeros_like(v)
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    for k in range(3):
        np.add.at(nrm, f[:, k], fn)
    key = {}
    for idx, p in enumerate(np.round(v, 4)):
        key.setdefault(tuple(p), []).append(idx)
    for idxs in key.values():
        if len(idxs) > 1:
            nrm[idxs] = nrm[idxs].sum(0)
    nrm /= np.maximum(np.linalg.norm(nrm, axis=1, keepdims=True), 1e-9)
    if nrm[:, 1].mean() < 0:
        f = f[:, ::-1]
        nrm = -nrm
    return v, np.array(uvs), nrm, f


def write_obj(path, v, uv, n, f):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w') as out:
        out.write('# Duckball MountainRing (tools/blender/env/mountains.py). 1 unit = 10 studs, Y up.\n')
        out.write('o MountainRing\n')
        for p in v:
            out.write('v %.4f %.4f %.4f\n' % tuple(p))
        for t in uv:
            out.write('vt %.5f %.5f\n' % tuple(t))
        for q in n:
            out.write('vn %.4f %.4f %.4f\n' % tuple(q))
        out.write('s 1\n')
        for a, b, c in f + 1:
            out.write('f %d/%d/%d %d/%d/%d %d/%d/%d\n' % (a, a, a, b, b, b, c, c, c))
    print('wrote', os.path.relpath(path), len(f), 'tris')


def build_texture(path):
    rows = TEX // QUARTERS
    img = np.zeros((TEX, TEX, 3))
    pad = 1.5 / TEX
    for q in range(QUARTERS):
        u = (np.arange(TEX) + 0.5) / TEX
        vv = (np.arange(rows) + 0.5) / rows
        u, vv = np.meshgrid(u, vv)
        a = (q + np.clip((u - pad) / (1 - 2 * pad), 0, 1)) / QUARTERS
        t = np.clip((vv - pad * QUARTERS) / (1 - 2 * pad * QUARTERS), 0, 1)
        h = height(a, t, 8)
        # slope from finite differences in studs
        da = 1.0 / (TEX * QUARTERS)
        dt = 1.0 / rows
        ring_len = 2 * np.pi * (R_IN + (R_OUT - R_IN) * t)
        hx = (height(a + da, t, 8) - height(a - da, t, 8)) / (2 * da * ring_len)
        hy = (height(a, np.clip(t + dt, 0, 1), 8) - height(a, np.clip(t - dt, 0, 1), 8)) / (2 * dt * (R_OUT - R_IN))
        slope = np.sqrt(hx * hx + hy * hy)
        # hollows are darker, crests lighter (cheap ambient occlusion): detail minus its blur
        coarse = height(a, t, 3)
        hollow = np.clip((coarse - h) / 40.0, -1, 1)

        hn = h / PEAK
        sand = np.array([0.80, 0.70, 0.55])  # desert floor / scree
        rock = np.array([0.64, 0.54, 0.44])  # warm brown rock (#A89788 family, a touch warmer)
        dark = np.array([0.45, 0.38, 0.33])  # gullies and steep faces
        pale = np.array([0.78, 0.72, 0.65])  # sun-bleached crests
        strata = 0.5 + 0.5 * np.sin(h * 0.14 + perlin(a * 40, t * 6, 40, 31) * 3.0)
        col = sand + (rock - sand) * smooth(0.03, 0.22, hn)[..., None]
        col = col * (1 - 0.10 * strata * smooth(0.1, 0.4, hn))[..., None]
        col = col + (dark - col) * (smooth(0.55, 1.5, slope) * 0.75)[..., None]
        col = col + (pale - col) * (smooth(0.45, 0.95, hn) * (1 - smooth(0.5, 1.3, slope)) * 0.6)[..., None]
        col = col * (1 - 0.30 * np.clip(hollow, 0, 1) + 0.12 * np.clip(-hollow, 0, 1))[..., None]
        grain = perlin(a * 700, t * 90, 700, 77)
        col = col * (1 + grain * 0.04)[..., None]
        # v = 0 is the bottom row of the image
        y0 = TEX - (q + 1) * rows
        img[y0:y0 + rows] = col[::-1]
    os.makedirs(os.path.dirname(path), exist_ok=True)
    Image.fromarray((np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8)).save(path, optimize=True)
    print('wrote', os.path.relpath(path))


def render_preview(obj_path, tex_path, out_path):
    import bpy
    import math
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.wm.obj_import(filepath=obj_path, forward_axis='NEGATIVE_Z', up_axis='Y')
    obj = bpy.context.selected_objects[0]
    obj.scale = (1 / SCALE,) * 3
    mat = bpy.data.materials.new('Mountain')
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes['Principled BSDF']
    tex = nt.nodes.new('ShaderNodeTexImage')
    tex.image = bpy.data.images.load(tex_path)
    nt.links.new(tex.outputs['Color'], bsdf.inputs['Base Color'])
    bsdf.inputs['Roughness'].default_value = 0.9
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    # desert floor
    bpy.ops.mesh.primitive_plane_add(size=6000, location=(0, 0, -0.5))
    floor = bpy.context.object
    fm = bpy.data.materials.new('Sand')
    fm.diffuse_color = (0.55, 0.43, 0.27, 1)
    fm.use_nodes = True
    fm.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (0.55, 0.43, 0.27, 1)
    floor.data.materials.append(fm)
    # sky and sun
    world = bpy.data.worlds.new('W')
    world.use_nodes = True
    bg = world.node_tree.nodes['Background']
    bg.inputs['Color'].default_value = (0.55, 0.66, 0.80, 1)
    bg.inputs['Strength'].default_value = 1.0
    bpy.context.scene.world = world
    sun = bpy.data.objects.new('Sun', bpy.data.lights.new('Sun', 'SUN'))
    sun.data.energy = 3.5
    sun.data.angle = math.radians(3)
    sun.rotation_euler = (math.radians(48), 0, math.radians(200))
    bpy.context.scene.collection.objects.link(sun)
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam'))
    cam.data.lens = 18
    cam.data.clip_end = 5000
    cam.location = (0, -60, 70)  # about pool level + dome height, looking across
    cam.rotation_euler = (math.radians(98), 0, math.radians(-35))
    bpy.context.scene.collection.objects.link(cam)
    sc = bpy.context.scene
    sc.camera = cam
    sc.render.engine = 'CYCLES'
    sc.cycles.samples = 24
    sc.cycles.use_denoising = True
    sc.render.threads_mode = 'FIXED'
    sc.render.threads = 2
    sc.render.resolution_x, sc.render.resolution_y = 1280, 540
    sc.view_settings.view_transform = 'Standard'
    sc.render.filepath = out_path
    bpy.ops.render.render(write_still=True)
    print('wrote', out_path)


def main():
    obj_path = os.path.abspath(os.path.join(ASSETS, 'meshes', 'MountainRing.obj'))
    tex_path = os.path.abspath(os.path.join(ASSETS, 'textures', 'mountain_ring.png'))
    v, uv, n, f = build_mesh()
    write_obj(obj_path, v, uv, n, f)
    size = (v.max(0) - v.min(0)) / SCALE
    print('size in studs: %.0f x %.0f x %.0f, lowest y %.2f' % (size[0], size[1], size[2], v[:, 1].min() / SCALE))
    build_texture(tex_path)
    if PREVIEW:
        render_preview(obj_path, tex_path, os.path.abspath(PREVIEW))


if __name__ == '__main__':
    main()
