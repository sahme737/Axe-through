"""HUD icon option renders for Axe Through (Blender as a Python module, Cycles CPU).

  python icons.py --style A --out /some/dir/A/            # glossy toy set
  python icons.py --style B --out /some/dir/B/            # low-poly gem set
  python icons.py --style A --only trophy,gem --out ...

Every icon is built from code (lathes, prisms, sweeps), framed by an orthographic
three-quarter camera so it fills about 80% of a 512x512 transparent frame, and lit
by the same key / rim / bounce rig. Writes <name>.png and tris.json into --out.
"""
import argparse
import json
import math
import os
import sys

import bpy  # noqa: I001  (must load before bmesh / mathutils)
import bmesh
import numpy as np
from mathutils import Matrix, Vector

STYLE = "A"
COL = None
MATS = {}


def A_or_B(a, b):
    return a if STYLE == "A" else b


# --------------------------------------------------------------------------- materials
def srgb(hexstr):
    h = hexstr.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return [(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4) for x in c] + [1.0]


def mat(hexstr, kind="plastic", glow=0.0):
    key = (hexstr, kind, glow)
    if key in MATS:
        return MATS[key]
    m = bpy.data.materials.new(hexstr + kind)
    m.use_nodes = True
    nt = m.node_tree
    p = nt.nodes["Principled BSDF"]
    col = srgb(hexstr)
    p.inputs["Base Color"].default_value = col
    rough = A_or_B(0.2, 0.42)
    metallic = 0.0
    coat = A_or_B(0.7, 0.0)
    if kind == "metal":
        metallic, rough = A_or_B(0.55, 0.45), A_or_B(0.22, 0.34)
    elif kind == "matte":
        rough, coat = A_or_B(0.5, 0.7), A_or_B(0.15, 0.0)
    p.inputs["Roughness"].default_value = rough
    p.inputs["Metallic"].default_value = metallic
    p.inputs["Coat Weight"].default_value = coat
    p.inputs["Coat Roughness"].default_value = 0.08
    # soft coloured rim: emission that grows towards grazing angles
    lw = nt.nodes.new("ShaderNodeLayerWeight")
    lw.inputs["Blend"].default_value = 0.5
    pw = nt.nodes.new("ShaderNodeMath")
    pw.operation = "POWER"
    pw.inputs[1].default_value = 2.5
    mul = nt.nodes.new("ShaderNodeMath")
    mul.operation = "MULTIPLY_ADD"
    mul.inputs[1].default_value = A_or_B(0.3, 0.2)
    mul.inputs[2].default_value = glow
    nt.links.new(lw.outputs["Facing"], pw.inputs[0])
    nt.links.new(pw.outputs[0], mul.inputs[0])
    nt.links.new(mul.outputs[0], p.inputs["Emission Strength"])
    lighter = [min(1.0, c * 0.6 + 0.4) for c in col[:3]] + [1.0]
    p.inputs["Emission Color"].default_value = lighter if glow == 0 else col
    MATS[key] = m
    return m


# --------------------------------------------------------------------------- mesh helpers
def finish(name, bm, material, bevel=0.0, flat=False):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    COL.objects.link(ob)
    me.materials.append(material)
    if STYLE == "A":
        if bevel > 0:
            b = ob.modifiers.new("bevel", "BEVEL")
            b.width = bevel
            b.segments = 4
            b.limit_method = "ANGLE"
            b.angle_limit = math.radians(24)
        if not flat:
            for poly in me.polygons:
                poly.use_smooth = True
            w = ob.modifiers.new("wn", "WEIGHTED_NORMAL")
            w.keep_sharp = True
            w.weight = 60
    else:
        if bevel > 0:
            b = ob.modifiers.new("bevel", "BEVEL")
            b.width = bevel * 0.55
            b.segments = 1
            b.limit_method = "ANGLE"
            b.angle_limit = math.radians(40)
    return ob


def lathe(profile, seg, material, bevel=0.0, name="lathe", flat=False):
    """Revolve (r, z) profile points about Z. Ends with r == 0 close to a point."""
    bm = bmesh.new()
    rings = []
    for r, z in profile:
        rings.append([bm.verts.new((r * math.cos(2 * math.pi * k / seg), r * math.sin(2 * math.pi * k / seg), z))
                      for k in range(seg)])
    for a, b in zip(rings[:-1], rings[1:]):
        for k in range(seg):
            bm.faces.new((a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k]))
    if profile[0][0] > 1e-6:
        bm.faces.new(rings[0])
    if profile[-1][0] > 1e-6:
        bm.faces.new(rings[-1])
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    return finish(name, bm, material, bevel, flat)


def prism(outline, depth, material, bevel=0.0, name="prism", flat=False):
    """Extrude an (x, z) outline along Y, centred on y = 0."""
    bm = bmesh.new()
    f = [bm.verts.new((x, -depth / 2, z)) for x, z in outline]
    b = [bm.verts.new((x, depth / 2, z)) for x, z in outline]
    n = len(outline)
    bm.faces.new(f)
    bm.faces.new(b[::-1])
    for k in range(n):
        bm.faces.new((f[k], f[(k + 1) % n], b[(k + 1) % n], b[k]))
    return finish(name, bm, material, bevel, flat)


def peaked(outline, front, back, material, name="peaked", rim=0.0, bevel=0.0):
    """Faceted solid: outline in the y=0 plane fanned to a front and a back apex."""
    bm = bmesh.new()
    n = len(outline)
    cx = sum(p[0] for p in outline) / n
    cz = sum(p[1] for p in outline) / n
    fa = bm.verts.new((cx, -front, cz))
    ba = bm.verts.new((cx, back, cz))
    if rim > 0:
        r1 = [bm.verts.new((x, -rim / 2, z)) for x, z in outline]
        r2 = [bm.verts.new((x, rim / 2, z)) for x, z in outline]
        for k in range(n):
            j = (k + 1) % n
            bm.faces.new((fa, r1[k], r1[j]))
            bm.faces.new((r1[k], r2[k], r2[j], r1[j]))
            bm.faces.new((ba, r2[j], r2[k]))
    else:
        r1 = [bm.verts.new((x, 0, z)) for x, z in outline]
        for k in range(n):
            j = (k + 1) % n
            bm.faces.new((fa, r1[k], r1[j]))
            bm.faces.new((ba, r1[j], r1[k]))
    return finish(name, bm, material, bevel, flat=True)


def ring_prism(outer, inner, depth, material, bevel=0.0, name="ring"):
    """Extruded ring: outer and inner (x, z) loops with the same point count."""
    bm = bmesh.new()
    n = len(outer)
    of = [bm.verts.new((x, -depth / 2, z)) for x, z in outer]
    ob_ = [bm.verts.new((x, depth / 2, z)) for x, z in outer]
    inf = [bm.verts.new((x, -depth / 2, z)) for x, z in inner]
    inb = [bm.verts.new((x, depth / 2, z)) for x, z in inner]
    for k in range(n):
        j = (k + 1) % n
        bm.faces.new((of[k], of[j], inf[j], inf[k]))
        bm.faces.new((ob_[k], ob_[j], inb[j], inb[k]))
        bm.faces.new((of[k], of[j], ob_[j], ob_[k]))
        bm.faces.new((inf[k], inf[j], inb[j], inb[k]))
    return finish(name, bm, material, bevel)


def sweep(path, radii, seg, material, closed=False, name="sweep", up=(0, 1, 0), squash=1.0, bevel=0.0):
    """Tube along a 3D polyline. radii is a number or one per point (0 closes to a point).
    squash scales the section along the transported 'up' axis."""
    P = np.asarray(path, float)
    n = len(P)
    R = np.full(n, radii, float) if np.isscalar(radii) else np.asarray(radii, float)
    bm = bmesh.new()
    rings = []
    u = np.asarray(up, float)
    for i in range(n):
        if closed:
            t = P[(i + 1) % n] - P[i - 1]
        else:
            t = P[min(i + 1, n - 1)] - P[max(i - 1, 0)]
        t /= np.linalg.norm(t)
        u = u - t * np.dot(u, t)
        u /= np.linalg.norm(u)
        v = np.cross(t, u)
        ring = []
        for k in range(seg):
            a = 2 * math.pi * k / seg
            ring.append(bm.verts.new(tuple(P[i] + R[i] * (math.cos(a) * v + squash * math.sin(a) * u))))
        rings.append(ring)
    pairs = list(zip(rings[:-1], rings[1:]))
    if closed:
        pairs.append((rings[-1], rings[0]))
    for a, b in pairs:
        for k in range(seg):
            bm.faces.new((a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k]))
    if not closed:
        if R[0] > 1e-6:
            bm.faces.new(rings[0])
        if R[-1] > 1e-6:
            bm.faces.new(rings[-1])
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    return finish(name, bm, material, bevel)


def sphere(r, material, name="sphere", scale=(1, 1, 1)):
    bm = bmesh.new()
    if STYLE == "A":
        bmesh.ops.create_uvsphere(bm, u_segments=32, v_segments=16, radius=r)
    else:
        bmesh.ops.create_icosphere(bm, subdivisions=2, radius=r)
    for v in bm.verts:
        v.co = Vector((v.co.x * scale[0], v.co.y * scale[1], v.co.z * scale[2]))
    return finish(name, bm, material)


def box(sx, sy, sz, material, bevel=0.0, name="box"):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * sx, v.co.y * sy, v.co.z * sz))
    return finish(name, bm, material, bevel)


def T(ob, loc=(0, 0, 0), rot=(0, 0, 0), scale=1.0):
    ob.location = loc
    ob.rotation_euler = [math.radians(a) for a in rot]
    ob.scale = (scale,) * 3 if np.isscalar(scale) else scale
    return ob


def group(objs, loc=(0, 0, 0), rot=(0, 0, 0), scale=1.0):
    e = bpy.data.objects.new("grp", None)
    COL.objects.link(e)
    for o in objs:
        o.parent = e
    return T(e, loc, rot, scale)


# --------------------------------------------------------------------------- 2D helpers
def round_poly(pts, radius, n=5):
    """Fillet every corner of a 2D polygon (style A softness)."""
    out = []
    m = len(pts)
    P = [np.asarray(p, float) for p in pts]
    for i in range(m):
        a, b, c = P[i - 1], P[i], P[(i + 1) % m]
        d1 = min(radius, 0.45 * np.linalg.norm(a - b))
        d2 = min(radius, 0.45 * np.linalg.norm(c - b))
        p0 = b + (a - b) / np.linalg.norm(a - b) * d1
        p1 = b + (c - b) / np.linalg.norm(c - b) * d2
        for k in range(n + 1):
            t = k / n
            out.append(tuple((1 - t) ** 2 * p0 + 2 * t * (1 - t) * b + t * t * p1))
    return out


def star_outline(points=5, ro=1.0, ri=0.5, phase=90.0):
    out = []
    for k in range(points * 2):
        r = ro if k % 2 == 0 else ri
        a = math.radians(phase) + math.pi * k / points
        out.append((r * math.cos(a), r * math.sin(a)))
    return out


def stroke(pts, width):
    """Outline polygon of a thick open polyline with mitred joins."""
    P = [np.asarray(p, float) for p in pts]
    left, right = [], []
    for i in range(len(P)):
        d0 = P[i] - P[i - 1] if i > 0 else P[1] - P[0]
        d1 = P[i + 1] - P[i] if i < len(P) - 1 else P[-1] - P[-2]
        d0, d1 = d0 / np.linalg.norm(d0), d1 / np.linalg.norm(d1)
        n0, n1 = np.array([-d0[1], d0[0]]), np.array([-d1[1], d1[0]])
        mtr = n0 + n1
        mtr /= np.linalg.norm(mtr)
        ln = width / 2 / max(0.35, np.dot(mtr, n0))
        left.append(tuple(P[i] + mtr * ln))
        right.append(tuple(P[i] - mtr * ln))
    return left + right[::-1]


def catmull(pts, per=8):
    P = [np.asarray(p, float) for p in pts]
    P = [P[0]] + P + [P[-1]]
    out = []
    for i in range(1, len(P) - 2):
        p0, p1, p2, p3 = P[i - 1], P[i], P[i + 1], P[i + 2]
        for k in range(per):
            t = k / per
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
                              + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3))
    out.append(P[-2])
    return out


def star_obj(material, size=1.0, depth=0.5, points=5, ri=0.5, name="star"):
    """Style A: puffy rounded star. Style B: faceted peaked star."""
    o = star_outline(points, size, size * ri)
    if STYLE == "A":
        return prism(round_poly(o, size * 0.16, 5), depth, material, bevel=depth * 0.42, name=name)
    return peaked(o, depth * 0.62, depth * 0.62, material, name=name)


def leaf(length, width, material, thick=0.3, name="leaf"):
    seg = A_or_B(20, 6)
    n = A_or_B(14, 5)
    prof = []
    for i in range(n + 1):
        t = i / n
        prof.append((width * (math.sin(math.pi * t) ** 0.75) * (1 - 0.25 * t), length * t))
    ob = lathe(prof, seg, material, name=name)
    for v in ob.data.vertices:
        t = v.co.z / length
        v.co.y = v.co.y * thick - 0.22 * length * t * t  # flatten and curl the tip back
    return ob


# --------------------------------------------------------------------------- the icons
def icon_trophy():
    gold, lite, dark = mat("#ffbe1c", "metal"), mat("#fff0a0", "plastic"), mat("#8a3fd0", "plastic")
    seg = A_or_B(40, 8)
    lathe([(0, 0), (0.62, 0), (0.62, 0.2), (0.47, 0.32), (0, 0.32)], seg, dark, bevel=0.05)
    lathe([(0, 0.3), (0.2, 0.3), (0.13, 0.6), (0.22, 0.8), (0, 0.8)], seg, gold, bevel=0.03)
    lathe([(0, 0.76), (0.34, 0.8), (0.66, 1.1), (0.82, 1.6), (0.86, 2.0), (0.74, 2.0), (0.7, 1.62),
           (0.54, 1.25), (0, 1.12)], seg, gold, bevel=0.035)
    for s in (-1, 1):
        path = catmull([(s * 0.8, 0, 1.86), (s * 1.12, 0, 1.92), (s * 1.3, 0, 1.62), (s * 1.12, 0, 1.28),
                        (s * 0.66, 0, 1.2)], per=A_or_B(8, 2))
        sweep(path, 0.125, A_or_B(14, 5), gold)
    st = star_obj(lite, 0.3, 0.16)
    T(st, (0, -0.8, 1.56), (-12, 0, 0))


def arrow_outline(a0, a1, head, ri, ro, flare, n):
    """Arc band from angle a0 to a1 (degrees) ending in an arrowhead that spans `head` degrees."""
    pts = []
    for i in range(n + 1):
        a = math.radians(a0 + (a1 - a0) * i / n)
        pts.append((ro * math.cos(a), ro * math.sin(a)))
    a = math.radians(a1)
    pts.append(((ro + flare) * math.cos(a), (ro + flare) * math.sin(a)))
    at = math.radians(a1 + head * (1 if a1 > a0 else -1))
    rm = (ri + ro) / 2
    pts.append((rm * math.cos(at), rm * math.sin(at)))
    pts.append(((ri - flare) * math.cos(a), (ri - flare) * math.sin(a)))
    for i in range(n, -1, -1):
        a = math.radians(a0 + (a1 - a0) * i / n)
        pts.append((ri * math.cos(a), ri * math.sin(a)))
    return pts


def icon_rebirth():
    m1, m2 = mat("#3aa0ff"), mat("#8fe0ff")
    o = arrow_outline(170, 52, 52, 0.56, 0.98, 0.26, A_or_B(18, 5))
    a = prism(o, 0.42, m1, bevel=0.1)
    b = prism(o, 0.42, m2, bevel=0.1)
    T(b, rot=(0, 180, 0))
    group([a, b], rot=(0, 0, 0))


def icon_trail():
    body, lite, head = mat("#9440ff"), mat("#d6a8ff"), mat("#ecd4ff", glow=0.05)
    n = A_or_B(20, 6)
    path, rad = [], []
    for i in range(n + 1):
        t = i / n
        p = (1 - t) ** 2 * np.array([-1.5, 0, -0.75]) + 2 * t * (1 - t) * np.array([0.1, 0, -0.75]) \
            + t * t * np.array([0.75, 0, 0.5])
        path.append(p)
        rad.append(0.56 * t ** 0.7)
    sweep(path, rad, A_or_B(20, 6), body, squash=0.75)
    sphere(0.62, head, scale=(1, 0.9, 1)).location = (0.8, -0.05, 0.58)
    for (off, ln, r0) in (((-0.3, 0, 0.62), 0.9, 0.17), ((0.5, 0, -0.72), 0.75, 0.15)):
        pp, rr = [], []
        for i in range(n + 1):
            t = i / n
            pp.append(np.array([-1.0 + ln * t + 0.25 * t * t, 0, -0.35 + 0.42 * t * t]) + np.array(off))
            rr.append(r0 * math.sin(math.pi * t) ** 0.6)
        sweep(pp, rr, A_or_B(12, 4), lite)


def sparkle(material, size, depth=None):
    depth = depth or size * 0.5
    o = star_outline(4, size, size * 0.3, 90)
    if STYLE == "A":
        return prism(round_poly(o, size * 0.08, 3), depth, material, bevel=depth * 0.4)
    return peaked(o, depth * 0.6, depth * 0.6, material)


def icon_aura():
    core, ring, white = mat("#ffd426", glow=0.12), mat("#ff8a1e"), mat("#fff6c8", glow=0.35)
    T(star_obj(core, 1.0, 0.56, ri=0.52), (0, 0, 0.12))
    n = A_or_B(48, 12)
    path = [(1.3 * math.cos(2 * math.pi * k / n), 1.3 * math.sin(2 * math.pi * k / n), 0) for k in range(n)]
    r = sweep(path, 0.13, A_or_B(12, 4), ring, closed=True, up=(0, 0, 1))
    T(r, (0, 0, -0.2), (-14, 14, 0))
    T(sparkle(white, 0.4), (-1.12, -0.2, 0.92))
    T(sparkle(white, 0.3), (1.12, -0.2, -0.86))
    T(sparkle(white, 0.24), (1.08, 0.1, 0.98))


def icon_pals():
    pot, rim, soil = mat("#e0703a", "matte"), mat("#f08a4c", "matte"), mat("#5c3420", "matte")
    green, lite = mat("#4fd13c"), mat("#8eea4e")
    seg = A_or_B(40, 8)
    lathe([(0, 0), (0.56, 0), (0.76, 0.74), (0, 0.74)], seg, pot, bevel=0.06)
    lathe([(0, 0.7), (0.9, 0.7), (0.92, 1.02), (0.74, 1.02), (0.72, 0.9), (0, 0.9)], seg, rim, bevel=0.05)
    lathe([(0, 0.85), (0.73, 0.85), (0.73, 0.95), (0, 1.0)], seg, soil)
    path = catmull([(0, 0, 0.9), (0.03, 0, 1.3), (-0.02, 0, 1.75)], per=A_or_B(6, 2))
    sweep(path, [0.1] * (len(path) - 1) + [0.085], A_or_B(12, 5), green)
    l1 = leaf(1.0, 0.36, green, 0.42)
    T(l1, (-0.02, 0, 1.68), (0, 52, 0))
    l2 = leaf(0.86, 0.32, lite, 0.42)
    T(l2, (-0.02, 0, 1.68), (0, -50, 0))


def icon_gift():
    green, lid, rib = mat("#34c95e"), mat("#5fe07e"), mat("#ff3d55")
    bv = 0.07
    parts = [T(box(1.5, 1.5, 1.05, green, bv), (0, 0, 0.525)),
             T(box(1.68, 1.68, 0.36, lid, bv), (0, 0, 1.2)),
             T(box(0.34, 1.53, 1.06, rib, 0.02), (0, 0, 0.53)),
             T(box(1.53, 0.34, 1.06, rib, 0.02), (0, 0, 0.53)),
             T(box(0.34, 1.72, 0.39, rib, 0.03), (0, 0, 1.2)),
             T(box(1.72, 0.34, 0.39, rib, 0.03), (0, 0, 1.2))]
    n = A_or_B(12, 4)
    prof = [(0.46 * (math.sin(math.pi * (i / n)) ** 0.6) * (0.35 + 0.65 * i / n), 0.92 * i / n) for i in range(n + 1)]
    for sgn in (-1, 1):
        lobe = lathe(prof, A_or_B(20, 6), rib)
        for v in lobe.data.vertices:
            v.co.x *= 0.62
        parts.append(T(lobe, (0, 0, 1.48), (0, sgn * 58, 0)))
    parts.append(T(sphere(0.24, rib, scale=(1, 1.25, 1)), (0, 0, 1.54)))
    group(parts, rot=(0, 0, 22))


def icon_gem():
    pink, = (mat("#ff3fb0"),)
    bm = bmesh.new()
    n = 8
    table = [bm.verts.new((0.52 * math.cos(2 * math.pi * (k + 0.5) / n), 0.52 * math.sin(2 * math.pi * (k + 0.5) / n), 0.42))
             for k in range(n)]
    girdle = [bm.verts.new((1.0 * math.cos(2 * math.pi * k / n), 1.0 * math.sin(2 * math.pi * k / n), 0.0))
              for k in range(n)]
    culet = bm.verts.new((0, 0, -1.05))
    bm.faces.new(table)
    for k in range(n):
        j = (k + 1) % n
        bm.faces.new((table[k], girdle[j], table[j]))   # star facets
        bm.faces.new((girdle[k], girdle[j], table[k]))  # kite halves
        bm.faces.new((girdle[k], culet, girdle[j]))
    ob = finish("gem", bm, pink, bevel=0.035, flat=True)
    if STYLE == "A":
        ob.modifiers["bevel"].segments = 2
    T(ob, rot=(-14, 0, 8))


def icon_quests():
    board, paper, clip = mat("#ff962e"), mat("#fff8ea", "matte"), mat("#aab4c8", "metal")
    check, line = mat("#34c95e"), mat("#c9bfb0", "matte")
    parts = [box(1.56, 0.16, 2.0, board, 0.09),
             T(box(1.26, 0.06, 1.6, paper, 0.02), (0, -0.1, -0.06)),
             T(box(0.78, 0.2, 0.26, clip, 0.05), (0, -0.08, 0.92)),
             T(box(0.4, 0.2, 0.2, clip, 0.05), (0, -0.08, 1.08))]
    tick = stroke([(-0.19, 0.03), (-0.05, -0.12), (0.2, 0.17)], 0.13)
    for row, z in enumerate((0.38, -0.08, -0.54)):
        parts.append(T(prism(tick, 0.1, check, 0.025), (-0.36, -0.15, z)))
        parts.append(T(box(0.56, 0.06, 0.13, line, 0.02), (0.22, -0.14, z)))
    group(parts, rot=(-8, 0, 4))


def icon_gear():
    steel, hub = mat("#a9c4e4", "metal"), mat("#e4f0ff", "metal")
    teeth = 8
    outer, inner = [], []
    for k in range(teeth):
        for frac, r in ((0.0, 0.76), (0.14, 1.02), (0.5, 1.02), (0.64, 0.76)):
            a = 2 * math.pi * (k + frac) / teeth
            outer.append((r * math.cos(a), r * math.sin(a)))
            inner.append((0.36 * math.cos(a), 0.36 * math.sin(a)))
    if STYLE == "A":  # finer hole so it stays round
        outer2, inner2 = [], []
        for i in range(len(outer)):
            a, b = np.array(outer[i]), np.array(outer[(i + 1) % len(outer)])
            ia = math.atan2(*inner[i][::-1])
            ib = math.atan2(*inner[(i + 1) % len(outer)][::-1])
            if ib < ia:
                ib += 2 * math.pi
            for s in range(3):
                t = s / 3
                outer2.append(tuple(a + (b - a) * t))
                ang = ia + (ib - ia) * t
                inner2.append((0.36 * math.cos(ang), 0.36 * math.sin(ang)))
        outer, inner = outer2, inner2
    g = ring_prism(outer, inner, 0.42, steel, bevel=0.07)
    seg = A_or_B(40, 16)
    ring_o = [(0.56 * math.cos(2 * math.pi * k / seg), 0.56 * math.sin(2 * math.pi * k / seg)) for k in range(seg)]
    ring_i = [(0.36 * math.cos(2 * math.pi * k / seg), 0.36 * math.sin(2 * math.pi * k / seg)) for k in range(seg)]
    h = ring_prism(ring_o, ring_i, 0.56, hub, bevel=0.05)
    group([g, h], rot=(0, 0, 0))


def icon_star():
    T(star_obj(mat("#ffc61a"), 1.0, 0.62, ri=0.52), rot=(0, 0, 0))


def icon_lock():
    body, shack, gold, dark = mat("#8f9bb4", "metal"), mat("#c8d2e6", "metal"), mat("#ffc21c", "metal"), mat("#2a2440", "matte")
    box(1.5, 0.66, 1.16, body, 0.13).location = (0, 0, 0)
    n = A_or_B(16, 5)
    path = [(-0.42, 0, 0.3), (-0.42, 0, 0.82)]
    for k in range(1, n):
        a = math.pi - math.pi * k / n
        path.append((0.42 * math.cos(a), 0, 0.82 + 0.42 * math.sin(a)))
    path += [(0.42, 0, 0.82), (0.42, 0, 0.3)]
    sweep(path, 0.14, A_or_B(14, 6), shack)
    plate = lathe([(0, 0), (0.32, 0), (0.32, 0.07), (0, 0.07)], A_or_B(32, 8), gold, bevel=0.025)
    T(plate, (0, -0.33, 0.02), (90, 0, 0))
    hole = lathe([(0, 0), (0.11, 0), (0.11, 0.04), (0, 0.04)], A_or_B(20, 8), dark)
    T(hole, (0, -0.4, 0.08), (90, 0, 0))
    T(prism([(-0.05, 0.05), (0.05, 0.05), (0.09, -0.2), (-0.09, -0.2)], 0.04, dark), (0, -0.42, 0.04))
    T(box(1.52, 0.68, 0.12, gold, 0.03), (0, 0, -0.42))


def icon_seed():
    shell, cap, green, lite = mat("#d9862e"), mat("#9a5420"), mat("#4fd13c"), mat("#8eea4e")
    seg = A_or_B(36, 8)
    n = A_or_B(16, 5)
    prof = []
    for i in range(n + 1):
        t = i / n
        prof.append((0.82 * (math.sin(math.pi * t ** 0.8) ** 0.7) * (1 - 0.35 * t), -0.85 + 1.75 * t))
    parts = [lathe(prof, seg, shell)]
    prof2 = [(r * 1.03, z) for r, z in prof if z <= -0.3]
    prof2.append((0.0, prof2[-1][1] + 0.02))
    parts.append(lathe(prof2, seg, cap))
    path = catmull([(0, 0, 0.85), (0.02, 0, 1.1), (-0.06, 0, 1.36)], per=A_or_B(5, 2))
    parts.append(sweep(path, 0.095, A_or_B(10, 5), green))
    parts.append(T(leaf(0.7, 0.26, green, 0.45), (-0.06, 0, 1.32), (0, 55, 0)))
    parts.append(T(leaf(0.58, 0.22, lite, 0.45), (-0.06, 0, 1.32), (0, -50, 0)))
    group(parts, rot=(0, 14, 0))


def icon_axe():
    wood, wrap, steel, edge, gold = mat("#a8622e", "matte"), mat("#6a3a1c", "matte"), mat("#7fb2ea", "metal"), \
        mat("#e8f6ff", "metal"), mat("#ffc21c", "metal")
    seg = A_or_B(20, 6)
    parts = [lathe([(0, -1.05), (0.15, -1.05), (0.13, 1.0), (0, 1.0)], seg, wood, bevel=0.03),
             lathe([(0, -1.14), (0.21, -1.14), (0.21, -0.94), (0, -0.94)], seg, gold, bevel=0.04),
             lathe([(0, 0.22), (0.24, 0.22), (0.24, 1.0), (0, 1.0)], seg, steel, bevel=0.04),
             lathe([(0, 0.98), (0.2, 0.98), (0.13, 1.18), (0, 1.36)], seg, gold, bevel=0.03)]
    for z in (-0.7, -0.5, -0.3):
        parts.append(lathe([(0, z), (0.175, z), (0.175, z + 0.1), (0, z + 0.1)], seg, wrap, bevel=0.02))
    n = A_or_B(12, 4)
    for s in (-1, 1):
        arc_o, arc_i = [], []
        for k in range(n + 1):
            a = math.radians(-62 + 124 * k / n)
            arc_o.append((s * (0.02 + 1.06 * math.cos(a)), 0.61 + 0.86 * math.sin(a)))
            arc_i.append((s * (-0.1 + 1.02 * math.cos(a)), 0.61 + 0.8 * math.sin(a)))
        blade = [(s * 0.1, 0.4), (s * 0.36, 0.34)] + arc_i + [(s * 0.36, 0.88), (s * 0.1, 0.82)]
        parts.append(prism(blade if s > 0 else blade[::-1], 0.26, steel, bevel=0.06))
        e = arc_o + arc_i[::-1]
        parts.append(prism(e if s > 0 else e[::-1], 0.11, edge, bevel=0.035))
    group(parts, loc=(0, 0, 0), rot=(0, 38, 0))


def icon_crown():
    gold, band, red, blue = mat("#ffc21c", "metal"), mat("#ffa010", "metal"), mat("#ff3d6a", glow=0.05), mat("#3ac0ff", glow=0.05)
    pts = 5
    per = A_or_B(12, 4)
    n = pts * per
    r0, th, flare, lo, hi = 0.84, 0.13, 0.18, 0.62, 1.42
    bm = bmesh.new()
    cols = []
    for k in range(n):
        a = 2 * math.pi * k / n - math.pi / 2
        u = (k % per) / per
        tri = 1 - abs(2 * u - 1)  # 0 at a point, 1 in the valley ... inverted below
        top = hi - (hi - lo) * tri
        c, s = math.cos(a), math.sin(a)
        rt = r0 + flare * top
        cols.append([bm.verts.new((r0 * c, r0 * s, 0)), bm.verts.new((rt * c, rt * s, top)),
                     bm.verts.new(((rt - th) * c, (rt - th) * s, top)), bm.verts.new(((r0 - th) * c, (r0 - th) * s, 0))])
    for k in range(n):
        a, b = cols[k], cols[(k + 1) % n]
        for i in range(4):
            j = (i + 1) % 4
            bm.faces.new((a[i], a[j], b[j], b[i]))
    finish("crown", bm, gold, bevel=0.03)
    seg = A_or_B(40, n)
    lathe([(r0 - th - 0.02, -0.06), (r0 + 0.07, -0.06), (r0 + 0.1, 0.24), (r0 - th - 0.02, 0.24)], seg, band, bevel=0.05)
    for k in range(pts):
        a = 2 * math.pi * k / pts - math.pi / 2
        rt = r0 + flare * hi - th / 2
        sphere(0.15, gold).location = (rt * math.cos(a), rt * math.sin(a), hi + 0.08)
        g = sphere(0.17, red if k % 2 == 0 else blue, scale=(1, 1, 1))
        g.location = ((r0 + 0.1) * math.cos(a), (r0 + 0.1) * math.sin(a), 0.1)


ICONS = {
    "trophy": icon_trophy, "rebirth": icon_rebirth, "trail": icon_trail, "aura": icon_aura,
    "pals": icon_pals, "gift": icon_gift, "gem": icon_gem, "quests": icon_quests, "gear": icon_gear,
    "star": icon_star, "lock": icon_lock, "seed": icon_seed, "axe": icon_axe, "crown": icon_crown,
}
# camera azimuth (degrees to the right of straight-on) and elevation per icon
VIEW = {"default": (24, 20), "rebirth": (20, 14), "gear": (22, 14), "star": (20, 12), "aura": (14, 10),
        "trail": (14, 14), "quests": (24, 12), "axe": (22, 10), "lock": (26, 14), "gem": (20, 24),
        "crown": (0, 24), "gift": (0, 26)}


# --------------------------------------------------------------------------- scene
def reset_scene():
    global COL
    bpy.ops.wm.read_factory_settings(use_empty=True)
    MATS.clear()
    sc = bpy.context.scene
    COL = sc.collection
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.use_denoising = True
    try:
        sc.cycles.denoiser = "OPENIMAGEDENOISE"
    except Exception:
        pass
    sc.cycles.max_bounces = 4
    sc.render.film_transparent = True
    sc.render.resolution_x = sc.render.resolution_y = 512
    sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    sc.view_settings.view_transform = "Standard"
    w = bpy.data.worlds.new("w")
    sc.world = w
    try:
        w.use_nodes = True
    except Exception:
        pass
    bg = w.node_tree.nodes.get("Background") or w.node_tree.nodes.new("ShaderNodeBackground")
    bg.inputs[0].default_value = (0.62, 0.68, 0.9, 1)
    bg.inputs[1].default_value = 0.3
    return sc


def add_light(name, loc, power, size, color=(1, 1, 1)):
    d = bpy.data.lights.new(name, "AREA")
    d.energy = power
    d.size = size
    d.color = color
    o = bpy.data.objects.new(name, d)
    COL.objects.link(o)
    o.location = loc
    o.rotation_euler = (Vector((0, 0, 0)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    return o


def frame_and_light(sc, az, el, fill=0.8):
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    pts, tris = [], 0
    for ob in sc.objects:
        if ob.type != "MESH":
            continue
        ev = ob.evaluated_get(dg)
        me = ev.to_mesh()
        me.calc_loop_triangles()
        tris += len(me.loop_triangles)
        mw = ev.matrix_world
        pts += [mw @ v.co for v in me.vertices]
        ev.to_mesh_clear()
    az, el = math.radians(az), math.radians(el)
    d = Vector((math.sin(az) * math.cos(el), -math.cos(az) * math.cos(el), math.sin(el)))
    rot = d.to_track_quat("Z", "Y").to_matrix().to_4x4()
    inv = rot.inverted()
    loc = [inv @ p for p in pts]
    xs, ys = [p.x for p in loc], [p.y for p in loc]
    cx, cy = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2
    span = max(max(xs) - min(xs), max(ys) - min(ys))
    cam = bpy.data.cameras.new("cam")
    cam.type = "ORTHO"
    cam.ortho_scale = span / fill
    co = bpy.data.objects.new("cam", cam)
    COL.objects.link(co)
    co.matrix_world = rot @ Matrix.Translation((cx, cy, 20))
    sc.camera = co
    # lights live in camera space so every icon gets the same highlights
    centre = rot @ Vector((cx, cy, sum(p.z for p in loc) / len(loc)))
    s = span / 2.4

    def L(name, v, power, size, color=(1, 1, 1)):
        o = add_light(name, (0, 0, 0), power * s * s, size * s, color)
        pos = centre + rot.to_3x3() @ (Vector(v) * s)
        o.location = pos
        o.rotation_euler = (centre - pos).to_track_quat("-Z", "Y").to_euler()

    L("key", (-3.2, 4.2, 5.0), 820, 4.0, (1.0, 0.97, 0.92))
    L("fill", (4.5, 0.5, 4.0), 160, 6.0, (0.85, 0.9, 1.0))
    L("rim", (3.4, 3.6, -4.5), 1500, 2.5, (0.9, 0.95, 1.0))
    L("rim2", (-4.2, 1.0, -4.0), 600, 2.5, (1.0, 0.9, 1.0))
    L("bounce", (0.5, -5.0, 2.0), 140, 5.0, (1.0, 0.85, 0.7))
    return tris


def main():
    global STYLE
    ap = argparse.ArgumentParser()
    ap.add_argument("--style", default="A")
    ap.add_argument("--out", required=True)
    ap.add_argument("--only", default="")
    ap.add_argument("--samples", type=int, default=72)
    ap.add_argument("--threads", type=int, default=2)
    a = ap.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else None)
    STYLE = a.style
    os.makedirs(a.out, exist_ok=True)
    names = [n for n in a.only.split(",") if n] or list(ICONS)
    tri_path = os.path.join(a.out, "tris.json")
    tris = json.load(open(tri_path)) if os.path.exists(tri_path) else {}
    for name in names:
        sc = reset_scene()
        sc.cycles.samples = a.samples
        sc.render.threads_mode = "FIXED"
        sc.render.threads = a.threads
        ICONS[name]()
        az, el = VIEW.get(name, VIEW["default"])
        tris[name] = frame_and_light(sc, az, el)
        sc.render.filepath = os.path.join(a.out, name + ".png")
        bpy.ops.render.render(write_still=True)
        print("ICON", name, tris[name], flush=True)
        json.dump(tris, open(tri_path, "w"), indent=1)


if __name__ == "__main__":
    main()
