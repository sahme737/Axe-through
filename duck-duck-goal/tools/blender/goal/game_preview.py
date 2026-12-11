"""Offline check of the GAME assets (not the flared preview funnel): loads the whirlpool OBJs from
assets/meshes and the team-neutral maps from assets/textures/pbr, composes them the way Roblox will
(AlphaMode Overlay over the part colour for the body and throat, alpha blending for the foam layers)
inside a straight-cone funnel, and renders one still.

usage: python3 game_preview.py --colour orange|blue --tier 1|2|3 --out <file.png> [--frame 0..59]
"""
import argparse
import math
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, HERE)
import common as C  # noqa: E402

C.FLARE = 1.0  # the game's collision funnel is a straight cone
import scene as S  # noqa: E402

MESHES = os.path.join(ROOT, "assets", "meshes")
PBR = os.path.join(ROOT, "assets", "textures", "pbr")
# Config.Colors.GoalInnerRed / GoalInnerBlue and Config.Goal.Whirlpool blends (sRGB 0..1)
INNER = {"orange": (254 / 255, 76 / 255, 13 / 255), "blue": (43 / 255, 107 / 255, 255 / 255)}
BODY_BLEND, THROAT_DARKEN = 0.35, 0.8
TIERS = {1: ["Baked"], 2: ["Body", "Foam", "Throat"], 3: ["Body", "Foam", "Lip", "Throat"]}
LAYERS = {  # mesh, colour map, mode, turns per loop
    "Body": ("GoalWaterBody", "GoalWaterBody_Color", "overlay", 1),
    "Baked": ("GoalWaterBody", "GoalWaterLow_Color", "overlay", 1),
    "Foam": ("GoalFoamArms", "GoalFoamArms_Color", "alpha", 2),
    "Lip": ("GoalLipFoam", "GoalLipFoam_Color", "alpha", -1),
    "Throat": ("GoalThroat", "GoalThroat_Color", "overlay", 3),
}


def lin(c):
    return tuple(((v + 0.055) / 1.055) ** 2.4 if v > 0.04045 else v / 12.92 for v in c)


def lerp(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def material(name, tex, mode, part_colour):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    img = nt.nodes.new("ShaderNodeTexImage")
    img.image = bpy.data.images.load(os.path.join(PBR, tex + ".png"))
    img.extension = "CLIP"
    if mode == "overlay":
        mix = nt.nodes.new("ShaderNodeMixRGB")
        mix.inputs[1].default_value = (*lin(part_colour), 1)
        nt.links.new(img.outputs["Alpha"], mix.inputs[0])
        nt.links.new(img.outputs["Color"], mix.inputs[2])
        nt.links.new(mix.outputs[0], b.inputs["Base Color"])
        b.inputs["Roughness"].default_value = 0.75
        if tex.startswith("GoalWater"):
            nm = nt.nodes.new("ShaderNodeTexImage")
            nm.image = bpy.data.images.load(os.path.join(PBR, "GoalWaterBody_Normal.png"))
            nm.image.colorspace_settings.name = "Non-Color"
            nmap = nt.nodes.new("ShaderNodeNormalMap")
            nt.links.new(nm.outputs["Color"], nmap.inputs["Color"])
            nt.links.new(nmap.outputs["Normal"], b.inputs["Normal"])
            ro = nt.nodes.new("ShaderNodeTexImage")
            ro.image = bpy.data.images.load(os.path.join(PBR, "GoalWaterBody_Roughness.png"))
            ro.image.colorspace_settings.name = "Non-Color"
            nt.links.new(ro.outputs["Color"], b.inputs["Roughness"])
    else:
        nt.links.new(img.outputs["Color"], b.inputs["Base Color"])
        nt.links.new(img.outputs["Alpha"], b.inputs["Alpha"])
        b.inputs["Roughness"].default_value = 0.6
    return m


def main():
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else sys.argv[1:]
    ap = argparse.ArgumentParser()
    ap.add_argument("--colour", default="orange")
    ap.add_argument("--tier", type=int, default=3)
    ap.add_argument("--out", required=True)
    ap.add_argument("--tex", default="/tmp/goalfx/tex")
    ap.add_argument("--frame", type=int, default=7)
    ap.add_argument("--res", default="640x360")
    args = ap.parse_args(argv)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    pal = C.PALETTES[args.colour]
    root = bpy.data.objects.new("GoalRoot", None)
    scene.collection.objects.link(root)
    root.location = (0, 0, C.MOUTH_HEIGHT)
    root.rotation_euler = (math.radians(90 - C.TILT), 0, 0)
    metal = S.build_funnel(root, pal, os.path.join(args.tex, args.colour))
    S.build_stand(metal)
    S.build_env()
    S.build_world()

    inner = INNER[args.colour]
    t = args.frame / C.FRAMES
    for key in TIERS[args.tier]:
        mesh, tex, mode, turns = LAYERS[key]
        before = set(bpy.data.objects)
        # goal space (-Z into the funnel, X right, Y up) is the preview root's local space as it is
        bpy.ops.wm.obj_import(filepath=os.path.join(MESHES, mesh + ".obj"), forward_axis="Y", up_axis="Z")
        ob = (set(bpy.data.objects) - before).pop()
        part = lerp(inner, (0, 0, 0), THROAT_DARKEN) if key == "Throat" else lerp(inner, (1, 1, 1), BODY_BLEND)
        ob.data.materials.clear()
        ob.data.materials.append(material(key, tex, mode, part))
        ob.parent = root
        ob.visible_shadow = False
        ob.rotation_euler = (0, 0, 2 * math.pi * turns * t)
        for mat in ob.data.materials:
            mat.use_backface_culling = True
        # Roblox draws single sided: hide the closing back strip from the camera
        nt = ob.data.materials[0].node_tree
        b = nt.nodes["Principled BSDF"]
        geo = nt.nodes.new("ShaderNodeNewGeometry")
        inv = nt.nodes.new("ShaderNodeMath")
        inv.operation = "SUBTRACT"
        inv.inputs[0].default_value = 1
        nt.links.new(geo.outputs["Backfacing"], inv.inputs[1])
        if b.inputs["Alpha"].links:
            mul = nt.nodes.new("ShaderNodeMath")
            mul.operation = "MULTIPLY"
            nt.links.new(b.inputs["Alpha"].links[0].from_socket, mul.inputs[0])
            nt.links.new(inv.outputs[0], mul.inputs[1])
            nt.links.new(mul.outputs[0], b.inputs["Alpha"])
        else:
            nt.links.new(inv.outputs[0], b.inputs["Alpha"])

    cam_data = bpy.data.cameras.new("Cam")
    cam = bpy.data.objects.new("Cam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    cam.location = (13, -58, 13)
    cam_data.lens = 32
    target = Vector((0, 3.5, 16.5))
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    w, h = (int(v) for v in args.res.split("x"))
    r = scene.render
    r.engine = "CYCLES"
    r.resolution_x, r.resolution_y, r.resolution_percentage = w, h, 100
    cy = scene.cycles
    cy.device = "CPU"
    cy.samples = 32
    cy.use_denoising = True
    cy.max_bounces = 3
    cy.transparent_max_bounces = 12
    scene.view_settings.view_transform = "Standard"
    r.filepath = args.out
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    main()
