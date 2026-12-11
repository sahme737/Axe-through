"""Game-ready export of duck A (v2): low-poly pieces with UVs + baked PBR maps.

    python3 tools/blender/duck/export_game.py

Writes tools/meshgen/duck_a.npz (the Duck3*/Hat3* pieces in duck space: origin = collision sphere
centre, faces -Z, Y up; read by tools/meshgen/models3.py, so gen.py stays the only writer of the OBJs,
manifest.json and MeshData.luau) and assets/textures/pbr/Duck3Body_{Color,Normal,Roughness}.png.
Then run: python3 tools/meshgen/gen.py && python3 tools/meshgen/check.py
"""
import os, sys, math
import numpy as np
import bpy, bmesh
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import duckgeo as G, options as O, scene as SC, accessories as A
ROOT = os.path.abspath(os.path.join(HERE, '..', '..', '..'))
NPZ = os.path.join(ROOT, 'tools', 'meshgen', 'duck_a.npz')
TEX = os.path.join(ROOT, 'assets', 'textures', 'pbr')
SCR = '/tmp/duck/export'; os.makedirs(SCR, exist_ok=True)
SIZE = 1024
BODY_TRIS, TIP_TRIS, MOHAWK_TRIS = 8800, 1400, 3600
LENS_LIFT, LENS_R, SHINE_LIFT, LOOK_MAX = 0.04, 0.50, 0.065, 0.07      # eye shells; LOOK_MAX = Config.Expressions.LookMax
LID_THICK = 0.078                                                   # eyelid shell above the eyeball: over the shine (0.065), so a look up slides under it
TIP_BURY = 0.22                                                     # wing-tip roots reach this much further into the body
CREAM = np.array([255, 242, 196]) / 255.0     # lighter overlay colour (alpha = paint * LIGHT_A)
DEEP = np.array([236, 60, 20]) / 255.0        # deeper overlay colour: orange on yellow, deeper red on red, plum on blue
LIGHT_A, DEEP_A = 0.54, 0.62

def to_game(v):      # Blender (x, y back, z up; duck faces -y) -> game (faces -Z, Y up). A rotation, no mirror.
    v = np.asarray(v, float); return np.stack([-v[:, 0], v[:, 2], v[:, 1]], 1)

def obj_from(name, V, F):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(map(float, v)) for v in V], [], [tuple(map(int, f)) for f in F]); me.update()
    ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob)
    for p in me.polygons: p.use_smooth = True
    return ob

def arrays(me):
    V = np.array([v.co[:] for v in me.vertices]); F = np.array([p.vertices[:] for p in me.polygons if len(p.vertices) == 3])
    return V, F

def outward(V, F):
    vol = np.einsum('ij,ij->i', V[F[:, 0]], np.cross(V[F[:, 1]], V[F[:, 2]])).sum()
    return F if vol > 0 else F[:, ::-1]

def clean(V, F):
    """Weld, drop unused verts and zero-area faces."""
    key = np.round(V / 1e-5).astype(np.int64); _, idx, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    F = inv.reshape(-1)[F]; V = V[idx]
    keep = (F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2]); F = F[keep]
    used = np.unique(F); remap = -np.ones(len(V), int); remap[used] = np.arange(len(used))
    return V[used], remap[F]

def decimate(V, F, target, name='dec'):
    ob = obj_from(name, V, F)
    bm = bmesh.new(); bm.from_mesh(ob.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(ob.data); bm.free()
    md = ob.modifiers.new('d', 'DECIMATE'); md.ratio = min(1.0, target / len(F)); md.use_collapse_triangulate = True
    dg = bpy.context.evaluated_depsgraph_get(); ev = ob.evaluated_get(dg).to_mesh()
    V2, F2 = arrays(ev); bpy.data.objects.remove(ob)
    return V2, F2

def vnormals(V, F):
    """Angle-weighted vertex normals on welded positions."""
    n = np.zeros_like(V)
    for k in range(3):
        a, b, c = V[F[:, k]], V[F[:, (k + 1) % 3]], V[F[:, (k + 2) % 3]]
        e1, e2 = b - a, c - a
        fn = np.cross(e1, e2); ar = np.linalg.norm(fn, axis=1, keepdims=True); fn = fn / np.maximum(ar, 1e-12)
        cosang = np.einsum('ij,ij->i', e1, e2) / np.maximum(np.linalg.norm(e1, axis=1) * np.linalg.norm(e2, axis=1), 1e-12)
        np.add.at(n, F[:, k], fn * np.arccos(np.clip(cosang, -1, 1))[:, None])
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)

# ------------------------------------------------------------------ body: low mesh, seams, UVs
def body_low(P):
    d, lo, r = G.build_field(P, 0.02)
    V, F = G.mesh_field(d, lo, r)
    V, F = decimate(V, F, BODY_TRIS, 'bodydec')
    ob = obj_from('Duck3Body', V, F)
    bm = bmesh.new(); bm.from_mesh(ob.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for co, no in (((0, 0, 0), (1, 0, 0)), ((0, 0, P.get('neck_seam_z', 0.90)), (0, 0, 1))):
        geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
        bmesh.ops.bisect_plane(bm, geom=geom, dist=0.002, plane_co=co, plane_no=no, clear_inner=False, clear_outer=False)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bmesh.ops.dissolve_degenerate(bm, dist=1e-4, edges=bm.edges[:])
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    zc = P.get('neck_seam_z', 0.90); TOL = 0.0025
    for v in bm.verts:        # verts the bisect snapped to a plane: put them exactly on it
        if abs(v.co.x) < TOL: v.co.x = 0.0
        if abs(v.co.z - zc) < TOL and v.co.y < 0.35: v.co.z = zc
    for e in bm.edges:
        a, b = e.verts[0].co, e.verts[1].co
        if abs(a.x) < TOL and abs(b.x) < TOL:
            e.seam = True
        elif abs(a.z - zc) < TOL and abs(b.z - zc) < TOL and a.y < 0.35 and b.y < 0.35:
            e.seam = True
    bm.to_mesh(ob.data); bm.free()
    for p in ob.data.polygons: p.use_smooth = True
    ob.data.uv_layers.new(name='UVMap')
    bpy.context.view_layer.objects.active = ob; ob.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    try:
        bpy.ops.uv.unwrap(method='MINIMUM_STRETCH', margin=0.02)
    except Exception as e:
        print('MINIMUM_STRETCH unavailable, using ANGLE_BASED:', e)
        bpy.ops.uv.unwrap(method='ANGLE_BASED', margin=0.02)
    bpy.ops.uv.select_all(action='SELECT')
    bpy.ops.uv.pack_islands(margin=0.02, rotate=True)
    bpy.ops.object.mode_set(mode='OBJECT'); ob.select_set(False)
    return ob

def split_uv(ob):
    """Blender mesh with per-loop UVs -> (v, f, n, uv) with vertices split at UV seams (normals from welded positions)."""
    me = ob.data; V = np.array([v.co[:] for v in me.vertices]); F = np.array([p.vertices[:] for p in me.polygons])
    N = vnormals(V, F)
    uvl = me.uv_layers.active.data
    key = {}; nv, nn, nuv, nf = [], [], [], []
    for p in me.polygons:
        tri = []
        for li in p.loop_indices:
            vi = me.loops[li].vertex_index; uv = uvl[li].uv
            k = (vi, round(uv[0], 5), round(uv[1], 5))
            if k not in key:
                key[k] = len(nv); nv.append(V[vi]); nn.append(N[vi]); nuv.append((uv[0], uv[1]))
            tri.append(key[k])
        nf.append(tri)
    return np.array(nv), np.array(nf), np.array(nn), np.array(nuv)

# ------------------------------------------------------------------ bakes
def bake_setup():
    sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = 8
    sc.render.threads_mode = 'FIXED'; sc.render.threads = 3
    sc.render.bake.margin = 16; sc.render.bake.margin_type = 'EXTEND'
    return sc

def new_image(name, col=(0, 0, 0, 1)):
    im = bpy.data.images.new(name, SIZE, SIZE, alpha=False, float_buffer=True); im.generated_color = col
    im.colorspace_settings.name = 'Non-Color'; return im

def pixels(im):
    a = np.array(im.pixels[:], np.float32).reshape(SIZE, SIZE, 4)
    return a[::-1]            # row 0 = image top

def bake_paint(low):
    """EMIT bake of the paint factors: R = lighter, G = deeper."""
    m = SC.body_material('A', 'yellow'); nt = m.node_tree
    light = warm = None
    for n in nt.nodes:
        if n.bl_idname == 'ShaderNodeMix':
            src = n.inputs['Factor'].links[0].from_socket
            if n.inputs['A'].is_linked: light = src
            else: warm = src
    comb = nt.nodes.new('ShaderNodeCombineColor'); nt.links.new(light, comb.inputs[0]); nt.links.new(warm, comb.inputs[1])
    em = nt.nodes.new('ShaderNodeEmission'); nt.links.new(comb.outputs[0], em.inputs[0])
    out = [n for n in nt.nodes if n.bl_idname == 'ShaderNodeOutputMaterial'][0]; nt.links.new(em.outputs[0], out.inputs['Surface'])
    img = new_image('paint'); tn = nt.nodes.new('ShaderNodeTexImage'); tn.image = img
    for n in nt.nodes: n.select = False
    tn.select = True; nt.nodes.active = tn
    low.data.materials.clear(); low.data.materials.append(m)
    bpy.context.view_layer.objects.active = low; low.select_set(True)
    bpy.ops.object.bake(type='EMIT')
    low.select_set(False)
    return pixels(img)

def bake_normal(low, hi):
    m = bpy.data.materials.new('nb'); m.use_nodes = True; nt = m.node_tree
    img = new_image('normal', (0.5, 0.5, 1, 1)); tn = nt.nodes.new('ShaderNodeTexImage'); tn.image = img
    for n in nt.nodes: n.select = False
    tn.select = True; nt.nodes.active = tn
    low.data.materials.clear(); low.data.materials.append(m)
    hi.data.materials.append(bpy.data.materials.new('hi'))
    for o in bpy.context.scene.objects: o.select_set(False)
    hi.select_set(True); low.select_set(True); bpy.context.view_layer.objects.active = low
    bpy.ops.object.bake(type='NORMAL', use_selected_to_active=True, cage_extrusion=0.05, max_ray_distance=0.12, normal_space='TANGENT')
    hi.select_set(False); low.select_set(False)
    return pixels(img)

# ------------------------------------------------------------------ small pieces (numpy)
def tri_quads(Q):
    return np.concatenate([Q[:, [0, 1, 2]], Q[:, [0, 2, 3]]])

def sphere(c, r, seg=24, rings=12, scale=(1, 1, 1)):
    V = [(0, 0, 1)]
    for i in range(1, rings):
        t = math.pi * i / rings
        for j in range(seg):
            p = 2 * math.pi * j / seg; V.append((math.sin(t) * math.cos(p), math.sin(t) * math.sin(p), math.cos(t)))
    V.append((0, 0, -1)); V = np.array(V) * r * np.array(scale) + np.array(c)
    F = []; last = len(V) - 1
    for j in range(seg):
        F.append((0, 1 + j, 1 + (j + 1) % seg))
        F.append((last, 1 + (rings - 2) * seg + (j + 1) % seg, 1 + (rings - 2) * seg + j))
    for i in range(rings - 2):
        for j in range(seg):
            a = 1 + i * seg + j; b = 1 + i * seg + (j + 1) % seg
            F.append((a, a + seg, b + seg)); F.append((a, b + seg, b))
    return V, np.array(F)

def cap_solid(c, axis, r, ang, depth, nr=6, ns=28):
    """Closed lens: spherical cap in front, cone to a point inside the eyeball behind."""
    V, F = G.cap(c, axis, r, ang, nr=nr, ns=ns)
    axis = G.unit(axis); apex = c + axis * (r * math.cos(math.radians(ang)) - depth)
    V = np.vstack([V, apex]); k = len(V) - 1; ring0 = 1 + (nr - 1) * ns
    back = [(k, ring0 + (j + 1) % ns, ring0 + j) for j in range(ns)]
    F = np.vstack([F, np.array(back)])
    return V, F

def merge2(parts):
    V, F, off = [], [], 0
    for v, f in parts:
        f = outward(v, np.asarray(f)); V.append(v); F.append(f + off); off += len(v)
    return np.vstack(V), np.vstack(F)

def face_pieces(P, B):
    out = {}
    for which, nm in (('upper', 'Duck3BeakUpper'), ('lower', 'Duck3BeakLower')):
        V, Q, _ = G.bill_part(B, which, N=23)
        V, F = clean(V, tri_quads(np.asarray(Q))); out[nm] = (V, outward(V, F))
    hx, hy, hz = B['hinge']
    # mouth = dark back wall + thin liners just inside both bill shells (floor and roof), so the open mouth reads
    # dark orange-red while the rims and the rolled lip stay beak colour
    mouth = [sphere((0, hy - 0.26, hz - 0.02), 1.0, 16, 8, (B['W'] * 0.80, 0.30, 0.24))]
    NL = 17
    for which, sign in (('lower', 1.0), ('upper', -1.0)):
        V, Q, _ = G.bill_part(B, which, N=NL)
        surf = V[:NL * NL] if which == 'lower' else V[NL * NL:]        # lower: its top face; upper: its underside
        S = surf.copy(); S[:, 0] *= 0.86; S[:, 1] = hy + (S[:, 1] - hy) * 0.965
        vis = S + np.array([0, 0, 0.03 * sign]); hid = S - np.array([0, 0, 0.02 * sign])
        VV = np.vstack([vis, hid]) if which == 'lower' else np.vstack([hid, vis])
        idx = np.arange(NL * NL).reshape(NL, NL); rim = np.zeros((NL, NL), bool); rim[0, :] = rim[-1, :] = rim[:, 0] = rim[:, -1] = True
        VV[NL * NL + idx[rim]] = VV[idx[rim]]
        v2, f2 = clean(VV, tri_quads(np.asarray(Q))); mouth.append((v2, f2))
    out['Duck3Mouth'] = merge2(mouth)
    whites, iris, pupil, shine = [], [], [], []
    fwd = np.array([0, -1.0, 0]); up = np.array([0, 0, 1.0])
    for sgn in (-1, 1):
        c, d, r = G.eye_frame(P, sgn)
        whites.append(sphere(c, r, 24, 12))
        go = P.get('gaze_out', 0.62); gz = G.unit(d * go + fwd * (1 - go) + np.array([0, 0, P.get('gaze_up', 0.0)]))
        # The game slides iris + pupil + shine flat in X/Y by up to Config.Expressions.LookMax (0.07), so they ride a
        # flatter lens (radius LENS_R, apex LENS_LIFT above the eyeball) that still clears the ball at full shift:
        # iris 0.04..0.052 above the eyeball, pupil 0.05..0.055, shine 0.065 (checked by look_clearance below).
        cl = c + gz * (r + LENS_LIFT - LENS_R)
        def lens_ang(ang, e):
            return math.degrees(math.asin(r * math.sin(math.radians(ang)) / (LENS_R + e)))
        iris.append(cap_solid(cl, gz, LENS_R, lens_ang(P.get('iris_ang', 40), 0), 0.10, 6, 28))
        pupil.append(cap_solid(cl, gz, LENS_R + 0.01, lens_ang(P.get('pupil_ang', 24), 0.01), 0.08, 5, 24))
        hd = G.unit(gz + 0.42 * up + 0.30 * np.array([-0.55, -0.3, 0]))
        shine.append(cap_solid(c, hd, r + SHINE_LIFT, P.get('shine_ang', 8.5), 0.03, 3, 16))
        if sgn > 0:
            for nm, (V, _) in (('iris', iris[-1]), ('pupil', pupil[-1]), ('shine', shine[-1])):
                front = V[:-1]                                    # all but the hidden apex behind
                worst = min((np.linalg.norm(front + LOOK_MAX * np.array([math.cos(a), 0, math.sin(a)]) - c, axis=1) - r).min()
                            for a in np.radians(np.arange(0, 360, 15)))
                rest = np.linalg.norm(front - c, axis=1) - r
                print(f'LOOK {nm}: lift {rest.min():.3f}..{rest.max():.3f}, least clearance at a {LOOK_MAX} shift {worst:.4f}')
                assert worst > 0.0, nm + ' clips the eyeball at the full look shift'
    out['Duck3EyeWhites'] = merge2(whites); out['Duck3Iris'] = merge2(iris)
    out['Duck3Pupils'] = merge2(pupil); out['Duck3EyeShine'] = merge2(shine)
    return out

def hats(P):
    out = {}
    mo = A.mohawk(P); V, F = arrays(mo.data); bpy.data.objects.remove(mo)
    V, F = decimate(V, F, MOHAWK_TRIS, 'mohawkdec'); V, F = clean(V, F); out['Hat3Mohawk'] = (V, outward(V, F))
    parts = A.goggles_game(P)
    out['Hat3GogglesStrap'] = merge2(parts['strap']); out['Hat3GogglesLenses'] = merge2(parts['lens'])
    return out

# ------------------------------------------------------------------ main
def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bake_setup()
    P = dict(O.params('A'), lid_thick=LID_THICK); B = O.bill('A')
    Pb = dict(P, socket_cut=False, wing_tips3d=[])       # body: moulded wing relief stays, no eye hole, no free tips
    low = body_low(Pb)
    ntri = len(low.data.polygons); print('body tris', ntri)
    d, lo, r = G.build_field(Pb, 0.016); Vh, Fh = G.mesh_field(d, lo, r)
    hi = obj_from('hi', Vh, Fh)
    bm = bmesh.new(); bm.from_mesh(hi.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(hi.data); bm.free()
    bm = bmesh.new(); bm.from_mesh(low.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(low.data); bm.free()
    paint_px = bake_paint(low); np.save(os.path.join(SCR, 'paint.npy'), paint_px)
    nrm_px = bake_normal(low, hi); np.save(os.path.join(SCR, 'normal.npy'), nrm_px)
    # ---- textures
    from PIL import Image
    L = np.clip(paint_px[..., 0], 0, 1); Wm = np.clip(paint_px[..., 1], 0, 1)
    aL, aW = L * LIGHT_A, Wm * DEEP_A
    alpha = np.clip(aL + aW, 0, 1)
    wsum = np.maximum(aL + aW, 1e-5)[..., None]
    rgb = (aL[..., None] * CREAM + aW[..., None] * DEEP) / wsum
    rgb = np.where((aL + aW)[..., None] < 1e-4, CREAM, rgb)
    rgba = np.concatenate([rgb, alpha[..., None]], -1)
    os.makedirs(TEX, exist_ok=True)
    Image.fromarray((np.clip(rgba, 0, 1) * 255 + 0.5).astype(np.uint8), 'RGBA').save(os.path.join(TEX, 'Duck3Body_Color.png'), optimize=True)
    Image.fromarray((np.clip(nrm_px[..., :3], 0, 1) * 255 + 0.5).astype(np.uint8), 'RGB').save(os.path.join(TEX, 'Duck3Body_Normal.png'), optimize=True)
    rough = 0.24 + 0.05 * L + 0.03 * Wm
    Image.fromarray((np.clip(rough, 0, 1) * 255 + 0.5).astype(np.uint8), 'L').save(os.path.join(TEX, 'Duck3Body_Roughness.png'), optimize=True)
    # ---- pieces
    pieces = {}
    v, f, n, uv = split_uv(low)
    pieces['Duck3Body'] = (to_game(v), f, to_game(n), uv)
    d, lo, r = G.build_tips(dict(P, tip_bury=TIP_BURY), 0.02); Vt, Ft = G.mesh_field(d, lo, r)
    Vt0, Ft0 = Vt, Ft
    for target in (TIP_TRIS, TIP_TRIS + 60, TIP_TRIS - 60, TIP_TRIS + 120, TIP_TRIS - 120):   # until the decimate stays watertight
        Vt, Ft = decimate(Vt0, Ft0, target, 'tipdec'); Vt, Ft = clean(Vt, Ft)
        e = np.sort(np.vstack([Ft[:, [0, 1]], Ft[:, [1, 2]], Ft[:, [2, 0]]]), axis=1)
        if (np.unique(e, axis=0, return_counts=True)[1] == 2).all():
            break
    else:
        raise SystemExit('wing tips: no watertight decimate found')
    small = {'Duck3Wings': (Vt, outward(Vt, Ft))}
    small.update(face_pieces(P, B)); small.update(hats(P))
    for k, (V, F) in small.items():
        V, F = clean(np.asarray(V, float), np.asarray(F)); F = outward(V, F)
        pieces[k] = (to_game(V), F, to_game(vnormals(V, F)), None)
    save = {}
    for k, (V, F, N, UV) in pieces.items():
        save[k + '_v'] = V; save[k + '_f'] = F; save[k + '_n'] = N
        if UV is not None: save[k + '_uv'] = UV
        print(f'{k:20s} {len(F):5d} tris  min {V.min(0).round(3)} max {V.max(0).round(3)}')
    np.savez_compressed(NPZ, **save)
    # ---- face coordinates for Config.Duck3.Face (game coords)
    c, dvec, r = G.eye_frame(P, 1); cg = to_game(c[None])[0]
    ew = pieces['Duck3EyeWhites'][0]; bu = pieces['Duck3BeakUpper'][0]; bl = pieces['Duck3BeakLower'][0]
    tip = bu[np.argmin(bu[:, 2])]; tipl = bl[np.argmin(bl[:, 2])]
    print('FACE eye centre', np.abs(cg).round(3) * np.array([1, 1, -1]), 'r', r, ' eye front z', ew[:, 2].min().round(3),
          ' upper beak tip', tip.round(3), ' lower beak tip', tipl.round(3), ' hinge (game)', (B['hinge'][0], B['hinge'][2], B['hinge'][1]))
    body = pieces['Duck3Body'][0]; print('BODY bounds', body.min(0).round(3), body.max(0).round(3), 'size', np.ptp(body, 0).round(3))

if __name__ == '__main__':
    main()
