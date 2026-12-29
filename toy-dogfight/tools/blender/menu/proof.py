"""Renders the files for upload the way Roblox will use them: only the .obj meshes, their four pictures and a plain part colour.
  python3 proof.py out.png talonMenu,1,x,y,angle talon,2,...   [SAMPLES= SCALE= CAM=x,y,z LENS=]"""
from common import *
OUT = os.environ.get("OUT", "/mnt/project-files/ToyDogfight/upload"); srgb = lambda r, g, b: tuple((c / 255 / 12.92 if c / 255 <= .04045 else ((c / 255 + .055) / 1.055) ** 2.4) for c in (r, g, b))
PAINT = {"workshop": (128, 128, 128), "talon": (122, 129, 138), "manta": (50, 54, 62), "arrow": (44, 47, 54), "grizzly": (112, 120, 108)}; TEAM = {1: (196, 52, 46), 2: (44, 96, 190)}
def mat(plane, slot, team):
    m = bpy.data.materials.new(slot); m.use_nodes = True; t = m.node_tree; b = t.nodes["Principled BSDF"]; L = t.links
    if slot == "Canopy": b.inputs["Base Color"].default_value = (*srgb(58, 50, 38), 1); b.inputs["Alpha"].default_value = .55; b.inputs["Roughness"].default_value = .06; b.inputs["Coat Weight"].default_value = 1; return m
    def im(w):
        n = t.nodes.new("ShaderNodeTexImage"); n.image = bpy.data.images.load(f"{OUT}/textures/{plane}_{w}.png", check_existing=True); n.image.colorspace_settings.name = "sRGB" if w == "Color" else "Non-Color"; n.image.alpha_mode = "CHANNEL_PACKED"; return n
    c = im("Color"); mix = t.nodes.new("ShaderNodeMix"); mix.data_type = "RGBA"; mix.inputs[6].default_value = (*srgb(*(TEAM[team] if slot == "Team" else PAINT[plane])), 1); L.new(c.outputs[0], mix.inputs[7]); L.new(c.outputs[1], mix.inputs[0]); L.new(mix.outputs[2], b.inputs["Base Color"])
    L.new(im("Roughness").outputs[0], b.inputs["Roughness"]); L.new(im("Metalness").outputs[0], b.inputs["Metallic"]); n = t.nodes.new("ShaderNodeNormalMap"); L.new(im("Normal").outputs[0], n.inputs["Color"]); L.new(n.outputs[0], b.inputs["Normal"])
    if os.environ.get("CULL"):                                                                      # what Roblox would not draw shines magenta
        g = t.nodes.new("ShaderNodeNewGeometry"); e = t.nodes.new("ShaderNodeEmission"); e.inputs[0].default_value = (1, 0, 1, 1); e.inputs[1].default_value = 3; x = t.nodes.new("ShaderNodeMixShader"); L.new(g.outputs["Backfacing"], x.inputs[0]); L.new(b.outputs[0], x.inputs[1]); L.new(e.outputs[0], x.inputs[2]); L.new(x.outputs[0], t.nodes["Material Output"].inputs[0])
    return m
if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True); out = sys.argv[1]
    for job in sys.argv[2:]:
        s, team, x, y, ang = job.split(","); plane = s.replace("Menu", ""); had = set(bpy.data.objects); bpy.ops.wm.obj_import(filepath=f"{OUT}/meshes/{s}.obj", forward_axis="NEGATIVE_Z", up_axis="Y")
        for o in set(bpy.data.objects) - had: o.data.materials.clear(); o.data.materials.append(mat(plane, o.name.split(".")[0].split("_")[2], int(team))); o.matrix_world = Matrix.Translation((float(x), float(y), 0)) @ Matrix.Rotation(math.radians(float(ang)), 4, "Z") @ o.matrix_world
    f = bpy.data.materials.new("floor"); f.use_nodes = True; f.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (.16, .17, .19, 1); bpy.ops.mesh.primitive_plane_add(size=200, location=(0, 0, -1.7 if not os.environ.get("CULL") else -30)); bpy.context.object.data.materials.append(f)
    w = bpy.data.worlds.new("w"); bpy.context.scene.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.32, .38, .48, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .5
    def area(loc, size, power, col):
        l = bpy.data.lights.new("a", "AREA"); l.size = size; l.energy = power; l.color = col; o = bpy.data.objects.new("a", l); o.location = loc; o.rotation_euler = (-Vector(loc)).to_track_quat("-Z", "Y").to_euler(); bpy.context.scene.collection.objects.link(o)
    area((-9, -10, 12), 7, 2300, (1, .93, .82)); area((12, 8, 7), 5, 1500, (.62, .78, 1)); area((-2, 12, 5), 4, 700, (1, .7, .45))
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); cam.location = tuple(float(q) for q in os.environ.get("CAM", "-11,-13,8").split(",")); cam.data.lens = float(os.environ.get("LENS", 45)); at = Vector(tuple(float(q) for q in os.environ.get("AT", "0,0,0").split(","))); cam.rotation_euler = (at - cam.location).to_track_quat("-Z", "Y").to_euler(); bpy.context.scene.collection.objects.link(cam); sc = bpy.context.scene; sc.camera = cam
    sc.render.engine = "CYCLES"; sc.cycles.samples = int(os.environ.get("SAMPLES", 24)); sc.cycles.use_denoising = True; sc.render.threads_mode = "FIXED"; sc.render.threads = 3; sc.render.resolution_x, sc.render.resolution_y = 1600, 900; sc.render.resolution_percentage = int(os.environ.get("SCALE", 100)); sc.view_settings.view_transform = "AgX"; sc.render.filepath = out; bpy.ops.render.render(write_still=True)
