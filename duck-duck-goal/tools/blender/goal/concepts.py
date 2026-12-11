"""Fresh goal concepts as stills (same pool, wall and camera as scene.py).

D "Big Gulp": giant vinyl duck head on the wall, its wide open bill is the goal mouth; `--pose gulp`
   shows the bill snapped shut, eyes bulging, cheeks puffed.
E "Splash Slide": striped inflatable pool-ring mouth, water-park bowl with the whirlpool lining, and a
   clear flume tube that carries the ball along the wall to a splash cannon.

usage: python3 concepts.py --concept D|E --colour orange|blue --pose idle|gulp --tex <dir> --out <file.png>
"""
import argparse
import math
import os
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import common as C  # noqa: E402
import scene as S  # noqa: E402

TAU = 2 * math.pi

BILL = {"orange": (1.0, 0.62, 0.02), "blue": (1.0, 0.55, 0.02)}
HEAD = {"orange": (0.95, 0.16, 0.02), "blue": (0.02, 0.20, 0.95)}


def ellipsoid(name, loc, scale, mat, parent, rot=(0, 0, 0), segs=48, rings=24):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=1, location=loc)
    ob = bpy.context.object
    ob.name = name
    ob.scale = scale
    ob.rotation_euler = rot
    bpy.ops.object.shade_smooth()
    ob.data.materials.append(mat)
    ob.parent = parent
    return ob


def beach_ball(loc, radius, parent=None):
    """Simple 6-panel beach ball (colour panels by longitude)."""
    cols = [(0.95, 0.1, 0.08), (1, 1, 1), (0.05, 0.25, 0.9), (1, 1, 1), (1.0, 0.8, 0.05), (1, 1, 1)]
    bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=24, radius=radius, location=loc)
    ob = bpy.context.object
    bpy.ops.object.shade_smooth()
    for i, c in enumerate(cols):
        ob.data.materials.append(S.principled(f"Ball{i}", c, rough=0.25))
    for p in ob.data.polygons:
        a = math.atan2(p.center.y, p.center.x) % TAU
        p.material_index = int(a / TAU * 6) % 6
    ob.rotation_euler = (0.9, 0.3, 0.4)
    if parent:
        ob.parent = parent
    return ob


def droplets(root, pts, pal, size=0.5):
    """Small emissive-white droplets (particles) at local points."""
    m = S.principled("Drop", pal["foam"], rough=0.3, emission=pal["foam"], strength=0.6)
    for p, s in pts:
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=size * s, location=p)
        ob = bpy.context.object
        bpy.ops.object.shade_smooth()
        ob.data.materials.append(m)
        ob.parent = root
        ob.visible_shadow = False


# ------------------------------------------------------------------ D: Big Gulp
def build_duck_head(root, pal, colour, pose, tex):
    gulp = pose == "gulp"
    vinyl = S.principled("Vinyl", HEAD[colour], rough=0.18, spec=0.55)
    billm = S.principled("Bill", BILL[colour], rough=0.22, spec=0.5)
    white = S.principled("EyeWhite", (0.98, 0.98, 0.98), rough=0.12)
    black = S.principled("Pupil", (0.01, 0.01, 0.012), rough=0.08)
    shine = S.principled("Shine", (1, 1, 1), rough=0.3, emission=(1, 1, 1), strength=1.5)
    tongue = S.principled("Tongue", (1.0, 0.32, 0.38), rough=0.25)

    head_r = 27.0
    head_z = -math.sqrt(head_r**2 - C.R_MOUTH**2)  # sphere meets the mouth circle at the mouth plane
    head_c = Vector((0, 0, head_z))
    if gulp:
        head = ellipsoid("Head", head_c, (head_r * 1.10, head_r * 0.95, head_r), vinyl, root, segs=64, rings=32)
    else:
        # head sphere open at the mouth circle (lathe, no boolean), lined with the scoring funnel as a gullet
        a0 = math.asin(C.R_MOUTH / head_r)
        prof = [(head_r * math.sin(a), head_z + head_r * math.cos(a)) for a in [a0 + (math.pi - a0) * i / 40 for i in range(41)]]
        head = S.lathe("Head", list(reversed(prof)), segs=64)
        head.data.materials.append(vinyl)
        head.parent = root
        prof = [(C.radius_at(i / 30), -C.DEPTH * i / 30) for i in range(31)]
        prof = prof + [(C.R_THROAT, -C.DEPTH - 8), (0.01, -C.DEPTH - 8)]
        gullet = S.lathe("Gullet", prof, uv_radius=C.R_UV)
        gullet.data.materials.append(S.textured("GulletMat", os.path.join(tex, "orange_inner.png"), rough=0.35, alpha=False))
        gullet.parent = root
        # the whirlpool water lining still runs inside the gullet (2 spinning shells + throat cone)
        tp = os.path.join(tex, colour)
        S.add_shell(root, "D_Water", S.textured("D_WaterMat", f"{tp}_a_glaze.png", rough=0.2), 0.3)
        S.add_shell(root, "D_Rings", S.textured("D_RingsMat", f"{tp}_a_rings.png", rough=0.45), 0.6, 0.04, 1.0)
        S.add_disc(root, "D_Throat", S.textured("D_ThroatMat", os.path.join(tex, "orange_throat_dark.png"), rough=0.6, spec=0.2), -C.DEPTH - 0.2)

    # bill: two thin, wide plates hinged at the mouth corners
    up_ang = math.radians(4 if gulp else 11)
    lo_ang = math.radians(-3 if gulp else -30)
    hinge_z = -1.0
    for name, ang, length, width, yoff, thick in (
        ("BillUpper", up_ang, 8.6 if not gulp else 12.5, 18.5, 16.8 if not gulp else 1.3, 1.3),
        ("BillLower", lo_ang, 13.0 if not gulp else 12.0, 17.5, -16.6 if not gulp else -1.3, 1.2),
    ):
        hinge = bpy.data.objects.new(name + "Hinge", None)
        bpy.context.scene.collection.objects.link(hinge)
        hinge.parent = root
        hinge.location = (0, yoff, hinge_z)
        hinge.rotation_euler = (-ang, 0, 0)  # +ang lifts the tip toward +Y
        plate = ellipsoid(name, (0, 0, length * 0.72), (width, thick, length), billm, hinge)
        if name == "BillUpper":
            nost = S.principled("Nostril", (0.55, 0.25, 0.0), rough=0.4)
            for sx in (-1, 1):
                ellipsoid("Nostril", (sx * 3.2, thick * 0.9, length * 1.0), (0.9, 0.35, 1.5), nost, hinge)
        elif not gulp:
            # tongue slide lying in the lower bill, water trickling down it
            ellipsoid("Tongue", (0, thick * 0.7, length * 0.6), (width * 0.55, 0.9, length * 0.95), tongue, hinge)
            wm = S.principled("Trickle", pal["water_light"], rough=0.1)
            wm.node_tree.nodes["Principled BSDF"].inputs["Alpha"].default_value = 0.7
            for sx, w, l in ((-3.5, 1.3, 0.75), (1.0, 1.8, 0.9), (5.0, 1.1, 0.65)):
                t = ellipsoid("Trickle", (sx, thick * 0.7 + 0.75, length * 0.62), (w, 0.3, length * l), wm, hinge)
                t.visible_shadow = False
        del plate

    # eyes perched on top, bulging over the bill; cheeks at the sides
    eye_r = 10.5 if gulp else 8.2
    for sx in (-1, 1):
        ec = Vector((sx * 9.6, 37.0 if not gulp else 38.0, 7.0))
        ellipsoid("Eye", ec, (eye_r, eye_r, eye_r), white, root)
        look = Vector((-sx * 0.12, -0.72 if not gulp else -0.55, 0.69)).normalized()
        pr = eye_r * (0.50 if not gulp else 0.30)
        pc = ec + look * (eye_r * 0.86)
        ellipsoid("Pupil", pc, (pr, pr, pr * 0.5), black, root, rot=(math.atan2(-look.y, look.z), 0, 0))
        if sx == 1:
            ellipsoid("Forehead", Vector((0, 30.5, -2.0)), (17.0, 14.0, 15.0), vinyl, root)
        ellipsoid("Shine", pc + Vector((sx * 0.2 + pr * 0.35, pr * 0.45, pr * 0.3)), (pr * 0.3,) * 3, shine, root)
        # brow / eyelid in head colour
        ellipsoid("Lid", ec + Vector((0, eye_r * 0.42, -eye_r * 0.30)), (eye_r * 1.08, eye_r * 1.0, eye_r * 1.0), vinyl, root)
        ck = 11.5 if gulp else 6.5
        ellipsoid("Cheek", Vector((sx * (23 if gulp else 21.5), -4, -7)), (ck, ck * 0.9, ck), vinyl, root)
    # tuft
    for i, (dx, dy, s) in enumerate(((0, 0, 4.2), (-2.5, -1.2, 3.0), (2.6, -1.0, 3.2))):
        ellipsoid("Tuft", Vector((dx, 44.0 + s * 0.6 + dy, -6 + i)), (s * 0.55, s, s * 0.55), vinyl, root, rot=(0.25, 0, dx * 0.12))

    if gulp:
        pts = []
        for i in range(46):
            a = S.hash01(i, 1) * TAU
            d = 6 + 20 * S.hash01(i, 2)
            pts.append((Vector((math.cos(a) * d * 1.3, math.sin(a) * d * 0.55 + 1, 14 + 12 * S.hash01(i, 3))), 0.7 + S.hash01(i, 4)))
        droplets(root, pts, pal, 0.5)
    else:
        pts = []
        for i in range(50):
            life = S.hash01(i, 2)
            a = S.hash01(i, 1) * TAU + TAU * life
            pts.append((S._wall_point(0.05 + 0.9 * life, a, 1.0 + S.hash01(i, 5)), 0.5 + 0.6 * S.hash01(i, 4)))
        droplets(root, pts, pal, 0.5)
        beach_ball(Vector((-26, -30, 30)), 6.0)


# ------------------------------------------------------------------ E: Splash Slide
def build_slide(root, pal, colour, tex):
    metal = S.build_funnel(root, pal, os.path.join(tex, colour))
    # hide the plain lip: replace with a fat striped inflatable ring
    bpy.data.objects["GoalLip"].hide_render = True
    ring_r, tube_r, segs, stripes = C.R_MOUTH + 2.4, 3.6, 96, 12
    verts, faces = [], []
    for j in range(segs):
        a = TAU * j / segs
        for k in range(20):
            b = TAU * k / 20
            r = ring_r - tube_r * math.cos(b)
            verts.append((r * math.cos(a), r * math.sin(a), 0.6 + tube_r * math.sin(b)))
    for j in range(segs):
        for k in range(20):
            j2, k2 = (j + 1) % segs, (k + 1) % 20
            faces.append((j * 20 + k, j * 20 + k2, j2 * 20 + k2, j2 * 20 + k))
    ring = S.new_mesh("PoolRing", verts, faces)
    ring.parent = root
    ring.data.materials.append(S.principled("RingA", pal["lip"], rough=0.15, spec=0.6))
    ring.data.materials.append(S.principled("RingB", (0.97, 0.97, 0.97), rough=0.15, spec=0.6))
    for p in ring.data.polygons:
        a = math.atan2(p.center.y, p.center.x) % TAU
        p.material_index = int(a / TAU * stripes) % 2
    # whirlpool lining (option B's heavy water) inside the bowl
    tp = os.path.join(tex, colour)
    S.add_shell(root, "E_Body", S.textured("E_BodyMat", f"{tp}_b_body.png", rough=0.12, spec=0.8, height=f"{tp}_b_body_height.png", bump=0.35), 0.3, swell=(5, 1.25, 0.65))
    S.add_shell(root, "E_Foam", S.textured("E_FoamMat", f"{tp}_b_foam.png", rough=0.6), 1.15)
    S.add_disc(root, "E_Throat", S.textured("E_ThroatMat", f"{tp}_throat_heavy.png", rough=0.5, spec=0.3), -C.DEPTH - 0.2)

    # clear flume tube along the wall (world space), ball riding inside, splash cannon at the end
    wall_y = 22.2
    pts = [(-9, wall_y - 3, 20), (-22, wall_y - 3.5, 26), (-36, wall_y - 3.5, 30), (-48, wall_y - 3.5, 24), (-52, wall_y - 4, 14), (-62, wall_y - 4.5, 9), (-72, wall_y - 8, 12)]
    cu = bpy.data.curves.new("Flume", "CURVE")
    cu.dimensions = "3D"
    sp = cu.splines.new("BEZIER")
    sp.bezier_points.add(len(pts) - 1)
    for p, co in zip(sp.bezier_points, pts):
        p.co = co
        p.handle_left_type = p.handle_right_type = "AUTO"
    cu.bevel_depth = 4.2
    cu.bevel_resolution = 8
    cu.resolution_u = 24
    tube = bpy.data.objects.new("Flume", cu)
    bpy.context.scene.collection.objects.link(tube)
    tm = S.principled("FlumeMat", tuple(0.5 * a + 0.5 for a in pal["water_light"]), rough=0.08, spec=0.7)
    tm.node_tree.nodes["Principled BSDF"].inputs["Alpha"].default_value = 0.38
    tube.data.materials.append(tm)
    tube.visible_shadow = False
    # team colour hoops on the tube
    hoop = S.principled("Hoop", pal["lip"], rough=0.2)
    for i in (1, 3, 5, 6):
        co = Vector(pts[i])
        tan = (Vector(pts[min(i + 1, len(pts) - 1)]) - Vector(pts[max(i - 1, 0)])).normalized()
        big = i == 6  # the splash cannon nozzle
        bpy.ops.mesh.primitive_torus_add(major_radius=5.6 if big else 4.7, minor_radius=1.5 if big else 0.75, location=co)
        ob = bpy.context.object
        ob.rotation_euler = tan.to_track_quat("Z", "Y").to_euler()
        ob.data.materials.append(hoop)
        bpy.ops.object.shade_smooth()
    beach_ball(Vector(pts[2]), 3.6)
    S.build_stand(metal)
    pts = []
    for i in range(50):
        life = S.hash01(i, 2)
        a = S.hash01(i, 1) * TAU + TAU * life
        pts.append((S._wall_point(0.05 + 0.9 * life, a, 1.0 + S.hash01(i, 5)), 0.5 + 0.6 * S.hash01(i, 4)))
    droplets(root, pts, pal, 0.5)


def main():
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else sys.argv[1:]
    ap = argparse.ArgumentParser()
    ap.add_argument("--concept", default="D")
    ap.add_argument("--colour", default="orange")
    ap.add_argument("--pose", default="idle")
    ap.add_argument("--tex", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--res", default="640x360")
    ap.add_argument("--samples", type=int, default=40)
    ap.add_argument("--threads", type=int, default=2)
    args = ap.parse_args(argv)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    pal = C.PALETTES[args.colour]
    root = bpy.data.objects.new("GoalRoot", None)
    scene.collection.objects.link(root)
    root.location = (0, 0, C.MOUTH_HEIGHT)
    root.rotation_euler = (math.radians(90 - C.TILT), 0, 0)
    S.build_env()
    S.build_world()
    cam_data = bpy.data.cameras.new("Cam")
    cam = bpy.data.objects.new("Cam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    if args.concept == "D":
        build_duck_head(root, pal, args.colour, args.pose, args.tex)
        cam.location = (22, -100, 14)
        target = Vector((0, 6, 33))
        cam_data.lens = 30
    else:
        build_slide(root, pal, args.colour, args.tex)
        cam.location = (-16, -96, 14)
        target = Vector((-31, 8, 19))
        cam_data.lens = 30
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()

    w, h = (int(v) for v in args.res.split("x"))
    r = scene.render
    r.engine = "CYCLES"
    r.resolution_x, r.resolution_y, r.resolution_percentage = w, h, 100
    r.threads_mode = "FIXED"
    r.threads = args.threads
    cy = scene.cycles
    cy.device = "CPU"
    cy.samples = args.samples
    cy.use_denoising = True
    cy.denoiser = "OPENIMAGEDENOISE"
    cy.max_bounces = 3
    cy.transparent_max_bounces = 12
    scene.view_settings.view_transform = "Standard"
    r.filepath = args.out
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    main()
