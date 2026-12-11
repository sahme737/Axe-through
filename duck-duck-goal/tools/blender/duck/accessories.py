"""Purple inflatable mohawk + pink swim-mask goggles (single lens, like the trailer)."""
import math
import numpy as np
import bpy, bmesh
import duckgeo as G
from skimage import measure

MOHAWK = (190, 140, 240); GOGGLE = (250, 150, 196)

def _srgb(c):
    return tuple(((x / 255.0) / 12.92 if x / 255.0 < 0.04045 else ((x / 255.0 + 0.055) / 1.055) ** 2.4) for x in c) + (1.0,)

def _mat(name, col, rough=0.25):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = _srgb(col); b.inputs['Roughness'].default_value = rough
    return m

def _obj(name, V, F):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(map(float, v)) for v in V], [], [tuple(map(int, f)) for f in F]); me.update()
    ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob)
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    for p in me.polygons: p.use_smooth = True
    return ob

def head_pt(P, az, el, off=0.0):
    """Point on the head ellipsoid (+offset) at azimuth az (0 = forward, + = duck's right... x>0), elevation el (deg)."""
    a, e = math.radians(az), math.radians(el)
    d = np.array([math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)])
    hc, hr = np.array(P['head_c']), np.array(P['head_r'])
    R = 1.0 / np.linalg.norm(d / hr)
    return hc + d * (R + off), d

def mohawk(P, res=0.022):
    hc, hr = np.array(P['head_c']), np.array(P['head_r'])
    lo = np.array([-0.5, hc[1] - 1.6, hc[2] - 0.7]); hi = np.array([0.5, hc[1] + 2.1, hc[2] + 2.3])
    n = np.ceil((hi - lo) / res).astype(int) + 1
    xs, ys, zs = (lo[i] + res * np.arange(n[i]) for i in range(3))
    X, Y, Z = np.meshgrid(xs, ys, zs, indexing='ij')
    flat = 0.88
    Xs = X / flat
    d = None
    # fan of spikes in the YZ plane: angle from +Z toward the back (+Y); negative = toward the forehead
    spikes = [(-26, 0.62, 0.30), (0, 0.86, 0.34), (27, 0.98, 0.36), (54, 0.88, 0.34), (80, 0.66, 0.30)]
    for ang, ln, rb in spikes:
        a = math.radians(ang)
        dirv = np.array([0, math.sin(a), math.cos(a)])
        R = 1.0 / np.linalg.norm(dirv / hr)
        base = hc + dirv * (R - 0.10)
        lean = math.radians(ang + 16)                      # spikes sweep back a little
        tipd = np.array([0, math.sin(lean), math.cos(lean)])
        tip = base + tipd * (ln + 0.10)
        ab = tip - base
        px, py, pz = Xs - base[0], Y - base[1], Z - base[2]
        t = np.clip((px * ab[0] + py * ab[1] + pz * ab[2]) / ab.dot(ab), 0, 1)
        dist = np.sqrt((px - t * ab[0]) ** 2 + (py - t * ab[1]) ** 2 + (pz - t * ab[2]) ** 2)
        rr = rb * (1 - t ** 2.0) ** 0.8 + 0.085
        di = (dist - rr) * flat
        d = di if d is None else G.smin(d, di, 0.03)
    # trim what is inside the head so the piece sits on the scalp
    dh = G.ell_d(X, Y, Z, hc, hr - 0.03)
    d = np.maximum(d, -dh)
    v, f, _, _ = measure.marching_cubes(d, 0.0, spacing=(res, res, res))
    ob = _obj('Mohawk', v + lo, f)
    ob.data.materials.append(_mat('Mohawk', MOHAWK, 0.28))
    return ob

def goggles(P):
    objs = []
    off = 0.20
    az_w, el_c, el_h = 66.0, 15.0, 27.0
    N = 96
    pts = []; inner = []
    def outline(t, s=1.0):
        c, sn = math.cos(t), math.sin(t)
        n = 3.2
        az = az_w * math.copysign(abs(c) ** (2 / n), c) * s
        el = el_h * math.copysign(abs(sn) ** (2 / n), sn) * s
        if sn < 0:   # nose notch on the bottom edge
            el += 13.0 * math.exp(-(az / 13.0) ** 2) * s
        return az, el_c + el
    def pos(az, el, o):
        # flatter than the head: blend toward a plane-ish shield so the lens reads as one pane
        p, d = head_pt(P, az, el, o + 0.10 * (1 - math.cos(math.radians(az))) * 0)
        return p
    for i in range(N):
        t = 2 * math.pi * i / N
        az, el = outline(t)
        pts.append(pos(az, el, off))
    # frame: bevelled curve
    cu = bpy.data.curves.new('GogFrame', 'CURVE'); cu.dimensions = '3D'
    sp = cu.splines.new('NURBS'); sp.points.add(N - 1)
    for p, q in zip(sp.points, pts): p.co = (*q, 1.0)
    sp.use_cyclic_u = True; sp.order_u = 4; cu.bevel_depth = 0.105; cu.bevel_resolution = 6; cu.resolution_u = 4
    ob = bpy.data.objects.new('GogFrame', cu); bpy.context.scene.collection.objects.link(ob)
    mg = _mat('Goggle', GOGGLE, 0.3); ob.data.materials.append(mg); objs.append(ob)
    # skirt: second, fatter tube closer to the face so the mask looks moulded, not a wire
    cu2 = bpy.data.curves.new('GogSkirt', 'CURVE'); cu2.dimensions = '3D'
    sp = cu2.splines.new('NURBS'); sp.points.add(N - 1)
    for i, p in enumerate(sp.points):
        az, el = outline(2 * math.pi * i / N, 1.03); p.co = (*pos(az, el, off - 0.10), 1.0)
    sp.use_cyclic_u = True; sp.order_u = 4; cu2.bevel_depth = 0.10; cu2.bevel_resolution = 6; cu2.resolution_u = 4
    ob = bpy.data.objects.new('GogSkirt', cu2); bpy.context.scene.collection.objects.link(ob); ob.data.materials.append(mg); objs.append(ob)
    # lens
    V = []; F = []; rings = 10
    for r in range(rings + 1):
        s = r / rings
        for i in range(N):
            az, el = outline(2 * math.pi * i / N, max(s, 1e-3))
            if r == 0: az, el = 0.0, el_c
            V.append(pos(az, el, off + 0.01))
    for r in range(rings):
        for i in range(N):
            a = r * N + i; b = r * N + (i + 1) % N
            F.append((a, b, b + N, a + N))
    ob = _obj('GogLens', np.array(V), F)
    m = bpy.data.materials.new('Lens'); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear()
    tr = nt.nodes.new('ShaderNodeBsdfTransparent'); tr.inputs[0].default_value = (0.90, 0.97, 1.0, 1)
    gl = nt.nodes.new('ShaderNodeBsdfGlossy'); gl.inputs['Roughness'].default_value = 0.03
    mix = nt.nodes.new('ShaderNodeMixShader'); mix.inputs[0].default_value = 0.10
    out = nt.nodes.new('ShaderNodeOutputMaterial')
    nt.links.new(tr.outputs[0], mix.inputs[1]); nt.links.new(gl.outputs[0], mix.inputs[2]); nt.links.new(mix.outputs[0], out.inputs[0])
    ob.data.materials.append(m); ob.visible_shadow = False; objs.append(ob)
    # strap: ribbon round the back of the head
    V = []; F = []; M = 64; hw = 0.13
    for i in range(M + 1):
        az = az_w - 3 + (360 - 2 * (az_w - 3)) * i / M
        el = el_c + 4 + 6 * math.sin(math.pi * i / M)
        for k, (de, o) in enumerate(((-1, 0.0), (-1, 0.055), (1, 0.055), (1, 0.0))):
            p, _ = head_pt(P, az, el + de * hw * 57.3 / 1.0 * 0.9, o + 0.012)
            V.append(p)
    for i in range(M):
        for k in range(4):
            a = i * 4 + k; b = i * 4 + (k + 1) % 4
            F.append((a, b, b + 4, a + 4))
    ob = _obj('GogStrap', np.array(V), F); ob.data.materials.append(mg)
    md = ob.modifiers.new('sub', 'SUBSURF'); md.levels = 2; md.render_levels = 2
    objs.append(ob)
    return objs

def _tube(path, radius, nside=8):
    """Closed tube (torus-like) round a closed path of points."""
    path = np.asarray(path, float); n = len(path); V = []; F = []
    cen = path.mean(0)
    for i in range(n):
        t = G.unit(path[(i + 1) % n] - path[i - 1]); out = G.unit((path[i] - cen) - t * np.dot(path[i] - cen, t)); b = np.cross(t, out)
        for k in range(nside):
            a = 2 * math.pi * k / nside; V.append(path[i] + radius * (math.cos(a) * out + math.sin(a) * b))
    for i in range(n):
        for k in range(nside):
            a = i * nside + k; b_ = i * nside + (k + 1) % nside; c = ((i + 1) % n) * nside + (k + 1) % nside; d = ((i + 1) % n) * nside + k
            F.append((a, b_, c)); F.append((a, c, d))
    return np.array(V), np.array(F)

def goggles_game(P):
    """Game pieces as closed numpy meshes: {'strap': [frame, skirt, strap], 'lens': [lens]}."""
    off = 0.20; az_w, el_c, el_h = 66.0, 15.0, 27.0
    def outline(t, s=1.0):
        c, sn = math.cos(t), math.sin(t); n = 3.2
        az = az_w * math.copysign(abs(c) ** (2 / n), c) * s; el = el_h * math.copysign(abs(sn) ** (2 / n), sn) * s
        if sn < 0: el += 13.0 * math.exp(-(az / 13.0) ** 2) * s
        return az, el_c + el
    N = 72
    frame = [head_pt(P, *outline(2 * math.pi * i / N), off)[0] for i in range(N)]
    skirt = [head_pt(P, *outline(2 * math.pi * i / N, 1.03), off - 0.10)[0] for i in range(N)]
    parts = [_tube(frame, 0.105, 8), _tube(skirt, 0.10, 8)]
    # strap: closed rounded band round the back of the head, capped at both ends (ends sit inside the frame)
    M = 48; hw = 0.13; V = []; F = []
    prof = [(-1, 0.0), (-1, 0.045), (-0.5, 0.06), (0.5, 0.06), (1, 0.045), (1, 0.0)]; K = len(prof)
    for i in range(M + 1):
        az = az_w - 3 + (360 - 2 * (az_w - 3)) * i / M; el = el_c + 4 + 6 * math.sin(math.pi * i / M)
        for de, o in prof:
            V.append(head_pt(P, az, el + de * hw * 57.3 * 0.9, o + 0.012)[0])
    for i in range(M):
        for k in range(K):
            a = i * K + k; b_ = i * K + (k + 1) % K; F.append((a, b_, b_ + K)); F.append((a, b_ + K, a + K))
    for base, rev in ((0, True), (M * K, False)):
        for k in range(1, K - 1):
            tri = (base, base + k, base + k + 1); F.append(tri[::-1] if rev else tri)
    parts.append((np.array(V), np.array(F)))
    # lens: thin closed pane
    R = 5; NL = 48; V = []; F = []
    for side, o in ((0, off + 0.02), (1, off - 0.01)):
        V.append(head_pt(P, 0.0, el_c, o)[0])
        for rr in range(1, R + 1):
            for i in range(NL):
                az, el = outline(2 * math.pi * i / NL, rr / R); V.append(head_pt(P, az, el, o)[0])
    per = 1 + R * NL
    for side in (0, 1):
        b0 = side * per
        def tri(a, b_, c): F.append((a, b_, c) if side == 0 else (a, c, b_))
        for i in range(NL):
            tri(b0, b0 + 1 + i, b0 + 1 + (i + 1) % NL)
        for rr in range(R - 1):
            for i in range(NL):
                a = b0 + 1 + rr * NL + i; b_ = b0 + 1 + rr * NL + (i + 1) % NL
                tri(a, a + NL, b_ + NL); tri(a, b_ + NL, b_)
    for i in range(NL):
        a = 1 + (R - 1) * NL + i; b_ = 1 + (R - 1) * NL + (i + 1) % NL
        F.append((a, a + per, b_ + per)); F.append((a, b_ + per, b_))
    return {'strap': parts, 'lens': [(np.array(V), np.array(F))]}

def build(P, which=('mohawk', 'goggles')):
    objs = []
    if 'mohawk' in which: objs.append(mohawk(P))
    if 'goggles' in which: objs += goggles(P)
    return objs
