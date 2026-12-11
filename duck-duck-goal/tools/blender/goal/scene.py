"""Build the goal + whirlpool preview scene and render frames with Cycles.

Everything here maps 1:1 to Roblox parts: a glossy funnel, 2-4 alpha-textured MeshPart shells that only
ROTATE about the funnel axis, a throat disc, and a modest number of particles. No volumetrics, no
refraction, no fluid simulation, no emissive tricks on the shells (plain lit alpha blending).

usage: python3 scene.py --option A|B|C|none --colour orange|blue --tex <dir> --out <dir>
                        [--frames 0,18,36 | all] [--res 640x360] [--samples 32] [--still]
"""
import argparse
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import common as C  # noqa: E402

TAU = 2 * math.pi


# ------------------------------------------------------------------ helpers
def new_mesh(name, verts, faces, uvs=None, smooth=True):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    if uvs is not None:
        layer = me.uv_layers.new(name="UVMap")
        for poly in me.polygons:
            for li in poly.loop_indices:
                layer.data[li].uv = uvs[me.loops[li].vertex_index]
    if smooth:
        for p in me.polygons:
            p.use_smooth = True
    me.update()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def lathe(name, profile, segs=96, uv_radius=None, closed_ring=True):
    """Revolve a list of (r, z) around Z. Faces wind so normals follow the profile's left side."""
    verts, uvs = [], []
    for r, z in profile:
        for j in range(segs):
            a = TAU * j / segs
            x, y = r * math.cos(a), r * math.sin(a)
            verts.append((x, y, z))
            if uv_radius:
                uvs.append((x / (2 * uv_radius) + 0.5, y / (2 * uv_radius) + 0.5))
    faces = []
    for i in range(len(profile) - 1):
        for j in range(segs):
            j2 = (j + 1) % segs
            faces.append((i * segs + j, i * segs + j2, (i + 1) * segs + j2, (i + 1) * segs + j))
    return new_mesh(name, verts, faces, uvs if uv_radius else None)


def principled(name, color, rough=0.5, metallic=0.0, spec=0.5, emission=None, strength=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metallic
    b.inputs["Specular IOR Level"].default_value = spec
    if emission:
        b.inputs["Emission Color"].default_value = (*emission, 1)
        b.inputs["Emission Strength"].default_value = strength
    return m


def textured(name, path, rough=0.3, spec=0.5, alpha=True, height=None, bump=0.0, neon=0.0, alpha_gain=1.0):
    """SurfaceAppearance equivalent: ColorMap (+alpha), flat roughness, optional bump (= NormalMap)."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(path)
    tex.extension = "CLIP"
    nt.links.new(tex.outputs["Color"], b.inputs["Base Color"])
    if alpha:
        if alpha_gain != 1.0:
            mul = nt.nodes.new("ShaderNodeMath")
            mul.operation = "MULTIPLY"
            mul.use_clamp = True
            mul.inputs[1].default_value = alpha_gain
            nt.links.new(tex.outputs["Alpha"], mul.inputs[0])
            nt.links.new(mul.outputs[0], b.inputs["Alpha"])
        else:
            nt.links.new(tex.outputs["Alpha"], b.inputs["Alpha"])
    b.inputs["Roughness"].default_value = rough
    b.inputs["Specular IOR Level"].default_value = spec
    if neon > 0:  # Roblox Neon material: unlit colour (bloom would add a soft halo on top)
        nt.links.remove(b.inputs["Base Color"].links[0])
        b.inputs["Base Color"].default_value = (0, 0, 0, 1)
        b.inputs["Specular IOR Level"].default_value = 0
        nt.links.new(tex.outputs["Color"], b.inputs["Emission Color"])
        b.inputs["Emission Strength"].default_value = neon
    if height:
        h = nt.nodes.new("ShaderNodeTexImage")
        h.image = bpy.data.images.load(height)
        h.image.colorspace_settings.name = "Non-Color"
        bn = nt.nodes.new("ShaderNodeBump")
        bn.inputs["Strength"].default_value = bump
        bn.inputs["Distance"].default_value = 0.6
        nt.links.new(h.outputs["Color"], bn.inputs["Height"])
        nt.links.new(bn.outputs["Normal"], b.inputs["Normal"])
    return m


def shell_profile(inset, q0, q1, steps=28):
    """Profile of a lining shell: the inner skin moved `inset` studs toward the axis."""
    pts = []
    for i in range(steps + 1):
        q = q0 + (q1 - q0) * i / steps
        r = C.radius_at(q)
        z = -C.DEPTH * q
        nr, nz = C.inward_normal(q)
        pts.append((r + nr * inset, z + nz * inset))
    return pts


# ------------------------------------------------------------------ the goal
def build_funnel(root, pal, tex):
    parts = []
    # inner skin + throat pipe (opaque, glossy)
    prof = [(C.radius_at(i / 40), -C.DEPTH * i / 40) for i in range(41)]
    inner = lathe("GoalInner", prof, uv_radius=C.R_UV)
    inner.data.materials.append(textured("InnerMat", f"{tex}_inner.png", rough=0.38, spec=0.35, alpha=False))
    parts.append(inner)
    pipe = lathe("GoalPipe", [(C.R_THROAT, -C.DEPTH), (C.R_THROAT, -C.DEPTH - 8), (0.01, -C.DEPTH - 8)])
    pipe.data.materials.append(principled("PipeMat", tuple(c * 0.6 for c in pal["inner_dark"]), rough=0.6))
    parts.append(pipe)
    # thick rounded lip
    lip_r, lip_t = C.R_MOUTH + 0.95, 1.45
    prof = [
        (lip_r - lip_t * math.cos(TAU * k / 20), 0.15 + lip_t * math.sin(TAU * k / 20)) for k in range(21)
    ]
    lip = lathe("GoalLip", prof)
    lip.data.materials.append(principled("LipMat", pal["lip"], rough=0.2, spec=0.45))
    parts.append(lip)
    # ribbed outer shell
    prof = []
    n = 120
    for i in range(n + 1):
        q = i / n
        rib = max(0.0, math.sin(q * math.pi * 9)) ** 0.6 * 0.55
        prof.append((C.radius_at(q) + 0.45 + rib, -C.DEPTH * q - 0.5))
    prof.append((C.R_THROAT + 0.9, -C.DEPTH - 8.5))
    shell = lathe("GoalShell", list(reversed(prof)))
    shell.data.materials.append(principled("ShellMat", pal["shell"], rough=0.25, spec=0.5))
    parts.append(shell)
    # metal collar + stand ring
    collar = lathe(
        "Collar",
        [(C.R_THROAT + 1.6, -C.DEPTH - 3.2), (C.R_THROAT + 1.6, -C.DEPTH - 1.6), (C.R_THROAT + 0.8, -C.DEPTH - 1.6)],
    )
    metal = principled("Metal", (0.72, 0.74, 0.78), rough=0.25, metallic=1.0)
    collar.data.materials.append(metal)
    parts.append(collar)
    for p in parts:
        p.parent = root
    return metal


def build_stand(metal):
    """Simple chrome frame from the wall to the funnel (world space)."""
    centre = Vector((0, 0, C.MOUTH_HEIGHT))
    axis = Vector((0, -math.cos(math.radians(C.TILT)), math.sin(math.radians(C.TILT))))
    side = Vector((1, 0, 0))
    up = axis.cross(side).normalized()
    for sx in (-1, 1):
        for su in (-1, 0.2):
            a = centre - axis * 9.5 + side * sx * 12.2 * (0.8 if su > 0 else 0.62) + up * su * 9
            b = Vector((sx * 13, 23.5, a.z - 5 if su < 0 else a.z + 2))
            d = b - a
            bpy.ops.mesh.primitive_cylinder_add(radius=0.38, depth=d.length, location=(a + b) / 2, vertices=12)
            ob = bpy.context.object
            ob.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
            ob.data.materials.append(metal)
            bpy.ops.object.shade_smooth()


def build_env():
    # pool water
    bpy.ops.mesh.primitive_plane_add(size=400, location=(0, -120, 0))
    water = bpy.context.object
    water.data.materials.append(principled("Pool", (0.05, 0.62, 0.66), rough=0.08, spec=0.6))
    # sand wall + coping behind the goal
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 65, 10))
    wall = bpy.context.object
    wall.scale = (400, 84, 60)
    wall.data.materials.append(principled("Sand", (0.60, 0.50, 0.35), rough=0.9))
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 22.2, 0.6))
    cop = bpy.context.object
    cop.scale = (400, 3, 2.2)
    cop.data.materials.append(principled("Coping", (0.78, 0.80, 0.84), rough=0.5))
    # chevron band high on the wall (just colour, for context)
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 22.9, 36))
    band = bpy.context.object
    band.scale = (400, 0.3, 2.4)
    band.data.materials.append(principled("Band", (0.95, 0.80, 0.12), rough=0.6))


def build_world():
    w = bpy.data.worlds.new("Sky")
    bpy.context.scene.world = w
    w.use_nodes = True
    nt = w.node_tree
    bg = nt.nodes["Background"]
    grad = nt.nodes.new("ShaderNodeTexGradient")
    coord = nt.nodes.new("ShaderNodeTexCoord")
    mapn = nt.nodes.new("ShaderNodeMapping")
    mapn.inputs["Rotation"].default_value = (0, -math.pi / 2, 0)
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.45
    ramp.color_ramp.elements[0].color = (0.62, 0.80, 0.98, 1)
    ramp.color_ramp.elements[1].position = 0.9
    ramp.color_ramp.elements[1].color = (0.16, 0.42, 0.95, 1)
    nt.links.new(coord.outputs["Generated"], mapn.inputs["Vector"])
    nt.links.new(mapn.outputs["Vector"], grad.inputs["Vector"])
    nt.links.new(grad.outputs["Color"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = 0.85
    sun = bpy.data.lights.new("Sun", "SUN")
    sun.energy = 2.3
    sun.angle = math.radians(3)
    so = bpy.data.objects.new("Sun", sun)
    bpy.context.scene.collection.objects.link(so)
    so.rotation_euler = (math.radians(52), math.radians(8), math.radians(-28))


# ------------------------------------------------------------------ option layer stacks
def twist(q, turns, bend=0.7):
    """Same spiral law as textures.twist()."""
    q = min(max(q, 0.0), 1.05)
    return TAU * turns * (q + bend * q * q) / (1 + bend)


def swell_shell(name, inset, q0, q1, arms, turns, amp, segs=120, steps=36):
    """A lining shell whose surface really bulges toward the axis along the spiral arms (mesh relief)."""
    verts, uvs, faces = [], [], []
    for i in range(steps + 1):
        q = q0 + (q1 - q0) * i / steps
        r0 = C.radius_at(q)
        z0 = -C.DEPTH * q
        nr, nz = C.inward_normal(q)
        fade = min(1.0, (q - q0) / 0.08) * min(1.0, (q1 - q) / 0.05 + 0.25)
        for j in range(segs):
            a = TAU * j / segs
            h = 0.5 + 0.5 * math.cos(arms * a + twist(q, turns))
            d = inset + amp * h * fade
            r, z = r0 + nr * d, z0 + nz * d
            x, y = r * math.cos(a), r * math.sin(a)
            verts.append((x, y, z))
            uvs.append((r0 * math.cos(a) / (2 * C.R_UV) + 0.5, r0 * math.sin(a) / (2 * C.R_UV) + 0.5))
    for i in range(steps):
        for j in range(segs):
            j2 = (j + 1) % segs
            faces.append((i * segs + j, i * segs + j2, (i + 1) * segs + j2, (i + 1) * segs + j))
    return new_mesh(name, verts, faces, uvs)


def add_shell(root, name, mat, inset, q0=0.0, q1=1.0, swell=None):
    if swell:
        ob = swell_shell(name, inset, q0, q1, *swell)
    else:
        ob = lathe(name, shell_profile(inset, q0, q1), uv_radius=C.R_UV)
    ob.data.materials.append(mat)
    ob.parent = root
    ob.visible_shadow = False
    return ob


def add_disc(root, name, mat, z, radius=C.R_DISC, dish=6.0):
    """Cone across the throat, tip pushed back by `dish`: the vortex seen going down the pipe."""
    prof = [(radius * (1 - i / 10), z - dish * (i / 10)) for i in range(10)] + [(0.01, z - dish)]
    ob = lathe(name, prof, uv_radius=radius * 1.02)
    ob.data.materials.append(mat)
    ob.parent = root
    ob.visible_shadow = False
    return ob


def build_option(option, root, pal, tex):
    """Returns (spinners, particles): spinners = [(object, revolutions per loop)],
    particles = dict describing the particle sets to draw each frame."""
    spin, parts = [], {}
    if option == "A":
        glaze = add_shell(root, "A_Glaze", textured("A_GlazeMat", f"{tex}_a_glaze.png", rough=0.2), 0.25, 0.0, 1.0)
        rings = add_shell(root, "A_Rings", textured("A_RingsMat", f"{tex}_a_rings.png", rough=0.45), 0.55, 0.02, 1.0)
        disc = add_disc(root, "A_Throat", textured("A_ThroatMat", f"{tex}_throat_dark.png", rough=0.6, spec=0.2), -C.DEPTH - 0.2)
        spin = [(glaze, 1), (rings, 2), (disc, 3)]
        parts = {"sparkle": 70, "droplet": 40}
    elif option == "B":
        body = add_shell(
            root,
            "B_Body",
            textured("B_BodyMat", f"{tex}_b_body.png", rough=0.12, spec=0.8, height=f"{tex}_b_body_height.png", bump=0.35),
            0.3,
            0.0,
            1.0,
            swell=(5, 1.25, 0.65),
        )
        foam = add_shell(root, "B_Foam", textured("B_FoamMat", f"{tex}_b_foam.png", rough=0.6), 1.15, 0.0, 1.0)
        collar = add_shell(root, "B_LipFoam", textured("B_LipMat", f"{tex}_lip_foam.png", rough=0.6), 1.4, 0.0, 0.4)
        disc = add_disc(root, "B_Throat", textured("B_ThroatMat", f"{tex}_throat_heavy.png", rough=0.5, spec=0.3), -C.DEPTH - 0.2)
        spin = [(body, 1), (foam, 2), (collar, -1), (disc, 3)]
        parts = {"droplet": 60}
    elif option == "C":
        s1 = add_shell(root, "C_Jets1", textured("C_Jets1Mat", f"{tex}_c_streaks1.png", rough=0.2), 0.3, 0.0, 1.0)
        s2 = add_shell(root, "C_Jets2", textured("C_Jets2Mat", f"{tex}_c_streaks2.png", rough=0.3), 0.7, 0.0, 1.0)
        # throat: foam swirl cone lit hard by the core light (an unlit glowing disc read as a ball stuck
        # in the throat, so the "bright core" is light on the water, not a glowing object)
        disc = add_disc(root, "C_Core", textured("C_CoreMat", f"{tex}_throat_heavy.png", rough=0.4), -C.DEPTH - 0.2)
        spin = [(s1, 2), (s2, 3), (disc, 4)]
        light = bpy.data.lights.new("CoreGlow", "POINT")  # Roblox PointLight in the throat
        light.energy = 2600
        light.color = pal["glow"]
        light.shadow_soft_size = 3
        lo = bpy.data.objects.new("CoreGlow", light)
        bpy.context.scene.collection.objects.link(lo)
        lo.parent = root
        lo.location = (0, 0, -C.DEPTH + 1)
        parts = {"mist": 26, "droplet": 50}
    return spin, parts


# ------------------------------------------------------------------ particles (rebuilt every frame)
def hash01(i, k):
    x = math.sin(i * 127.1 + k * 311.7) * 43758.5453
    return x - math.floor(x)


def particle_states(kind, count, t):
    """t = loop phase 0..1. Returns list of (local position, size, brightness)."""
    out = []
    for i in range(count):
        a0 = hash01(i, 1) * TAU
        ph = hash01(i, 2)
        if kind == "sparkle":  # sits on the wall, orbits slowly, twinkles (ParticleEmitter, ZOffset, short life)
            q = 0.08 + 0.85 * hash01(i, 3) ** 0.8
            age = (t * 3 + ph) % 1.0
            ang = a0 + TAU * t * 1
            inset = 0.9
            size = 0.42 * math.sin(math.pi * age) ** 2 * (0.6 + 0.8 * hash01(i, 4))
        elif kind == "droplet":  # flung along the wall, spiralling into the throat
            life = (t * (1 + (i % 2)) + ph) % 1.0
            q = 0.04 + 0.98 * life ** 1.4
            ang = a0 + TAU * (1.2 * life + 0.6 * life * life)
            inset = 0.9 + 1.6 * math.sin(math.pi * life) * hash01(i, 5)
            size = (0.30 + 0.25 * hash01(i, 4)) * (1 - 0.6 * life) * min(1, life * 8)
        else:  # mist: soft puffs just inside the mouth, drawn in and fading
            life = (t * 2 + ph) % 1.0
            q = 0.05 + 0.55 * life
            ang = a0 + TAU * 0.5 * life
            inset = 1.0 + 1.5 * hash01(i, 5)
            size = (2.2 + 2.0 * hash01(i, 4)) * (0.6 + 0.6 * life)
            out.append((_wall_point(q, ang, inset), size, math.sin(math.pi * life) ** 1.5))
            continue
        out.append((_wall_point(q, ang, inset), size, 1.0))
    return out


def _wall_point(q, ang, inset):
    q = min(q, 1.0)
    r = C.radius_at(q)
    nr, nz = C.inward_normal(q)
    r += nr * inset
    z = -C.DEPTH * q + nz * inset
    return Vector((r * math.cos(ang), r * math.sin(ang), z))


def make_particle_objects(parts, pal):
    objs = {}
    for kind in parts:
        me = bpy.data.meshes.new("P_" + kind)
        ob = bpy.data.objects.new("P_" + kind, me)
        bpy.context.scene.collection.objects.link(ob)
        ob.visible_shadow = False
        m = bpy.data.materials.new("PM_" + kind)
        m.use_nodes = True
        nt = m.node_tree
        b = nt.nodes["Principled BSDF"]
        # round soft dot from the quad's UV (the particle texture)
        uv = nt.nodes.new("ShaderNodeTexCoord")
        grad = nt.nodes.new("ShaderNodeTexGradient")
        grad.gradient_type = "SPHERICAL"
        mp = nt.nodes.new("ShaderNodeMapping")
        mp.inputs["Location"].default_value = (-1, -1, 0)
        mp.inputs["Scale"].default_value = (2, 2, 1)
        nt.links.new(uv.outputs["UV"], mp.inputs["Vector"])
        nt.links.new(mp.outputs["Vector"], grad.inputs["Vector"])
        attr = nt.nodes.new("ShaderNodeVertexColor")
        attr.layer_name = "fade"
        mul = nt.nodes.new("ShaderNodeMath")
        mul.operation = "MULTIPLY"
        pw = nt.nodes.new("ShaderNodeMath")
        pw.operation = "POWER"
        nt.links.new(grad.outputs["Fac"], pw.inputs[0])
        if kind == "mist":
            pw.inputs[1].default_value = 1.6
            b.inputs["Base Color"].default_value = (*pal["foam"], 1)
            b.inputs["Roughness"].default_value = 1
            gain = 0.5
        else:
            pw.inputs[1].default_value = 0.7 if kind == "droplet" else 1.2
            b.inputs["Base Color"].default_value = (*pal["foam"], 1)
            b.inputs["Emission Color"].default_value = (*pal["foam"], 1)
            b.inputs["Emission Strength"].default_value = 1.0 if kind == "droplet" else 2.2
            gain = 1.0
        g = nt.nodes.new("ShaderNodeMath")
        g.operation = "MULTIPLY"
        g.inputs[1].default_value = gain
        nt.links.new(pw.outputs[0], mul.inputs[0])
        nt.links.new(attr.outputs["Alpha"], mul.inputs[1])
        nt.links.new(mul.outputs[0], g.inputs[0])
        nt.links.new(g.outputs[0], b.inputs["Alpha"])
        me.materials.append(m)
        objs[kind] = ob
    return objs


def update_particles(objs, parts, t, root_matrix, cam):
    right = cam.matrix_world.to_3x3() @ Vector((1, 0, 0))
    up = cam.matrix_world.to_3x3() @ Vector((0, 1, 0))
    for kind, count in parts.items():
        verts, faces, uvs, fades = [], [], [], []
        for pos, size, bright in particle_states(kind, count, t):
            if size <= 0.01:
                continue
            p = root_matrix @ pos
            base = len(verts)
            h = size / 2
            verts += [p - right * h - up * h, p + right * h - up * h, p + right * h + up * h, p - right * h + up * h]
            uvs += [(0, 0), (1, 0), (1, 1), (0, 1)]
            fades += [bright] * 4
            faces.append((base, base + 1, base + 2, base + 3))
        old = objs[kind].data
        me = bpy.data.meshes.new("P_" + kind)
        me.from_pydata(verts, [], faces)
        layer = me.uv_layers.new(name="UVMap")
        col = me.color_attributes.new("fade", "FLOAT_COLOR", "POINT")
        for i, f in enumerate(fades):
            col.data[i].color = (1, 1, 1, f)
        for poly in me.polygons:
            for li in poly.loop_indices:
                layer.data[li].uv = uvs[me.loops[li].vertex_index]
        me.materials.append(old.materials[0])
        objs[kind].data = me
        bpy.data.meshes.remove(old)


# ------------------------------------------------------------------ main
def main():
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else sys.argv[1:]
    ap = argparse.ArgumentParser()
    ap.add_argument("--option", default="B")
    ap.add_argument("--colour", default="orange")
    ap.add_argument("--tex", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--frames", default="0")
    ap.add_argument("--res", default="640x360")
    ap.add_argument("--samples", type=int, default=32)
    ap.add_argument("--threads", type=int, default=3)
    ap.add_argument("--close", action="store_true", help="closer camera for stills")
    args = ap.parse_args(argv)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    pal = C.PALETTES[args.colour]
    tex = os.path.join(args.tex, args.colour)

    root = bpy.data.objects.new("GoalRoot", None)
    scene.collection.objects.link(root)
    root.location = (0, 0, C.MOUTH_HEIGHT)
    root.rotation_euler = (math.radians(90 - C.TILT), 0, 0)  # local +Z (out of the mouth) -> toward -Y and up

    metal = build_funnel(root, pal, tex)
    build_stand(metal)
    build_env()
    build_world()
    spin, parts = build_option(args.option, root, pal, tex)

    cam_data = bpy.data.cameras.new("Cam")
    cam = bpy.data.objects.new("Cam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    if args.close:
        cam.location = (9, -40, 15)
        cam_data.lens = 36
    else:
        cam.location = (13, -58, 13)
        cam_data.lens = 32
    target = Vector((0, 3.5, 16.5))
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()

    w, h = (int(v) for v in args.res.split("x"))
    r = scene.render
    r.engine = "CYCLES"
    r.resolution_x, r.resolution_y, r.resolution_percentage = w, h, 100
    r.threads_mode = "FIXED"
    r.threads = args.threads
    r.image_settings.file_format = "PNG"
    cy = scene.cycles
    cy.device = "CPU"
    cy.samples = args.samples
    cy.use_adaptive_sampling = True
    cy.adaptive_threshold = 0.05
    cy.use_denoising = True
    cy.denoiser = "OPENIMAGEDENOISE"
    cy.max_bounces = 3
    cy.diffuse_bounces = 2
    cy.glossy_bounces = 2
    cy.transparent_max_bounces = 12
    cy.caustics_reflective = False
    cy.caustics_refractive = False
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"

    pobjs = make_particle_objects(parts, pal)
    frames = range(C.FRAMES) if args.frames == "all" else [int(f) for f in args.frames.split(",")]
    os.makedirs(args.out, exist_ok=True)
    bpy.context.view_layer.update()
    for f in frames:
        path = os.path.join(args.out, f"{args.option}_{args.colour}_{f:03d}.png")
        if os.path.exists(path) and args.frames == "all":
            continue
        t = (f % C.FRAMES) / C.FRAMES
        for ob, revs in spin:
            ob.rotation_euler = (0, 0, TAU * revs * t)  # this sign makes the spirals travel toward the throat
        bpy.context.view_layer.update()
        update_particles(pobjs, parts, t, root.matrix_world, cam)
        r.filepath = path
        bpy.ops.render.render(write_still=True)
    print("done", args.option, args.colour)


if __name__ == "__main__":
    main()
