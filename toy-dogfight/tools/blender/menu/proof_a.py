"""The night workshop put together only from the files for upload, at the places in workshop.json, seen by the Roblox camera.
  python3 proof_a.py [samples] [scale]"""
from proof import *
import json, workshop as WS
C = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))                                       # Roblox -> here, in studs
v = lambda p: C @ Vector(p)
def put(cf, scale=1.0):
    r = C @ Matrix((cf[3:6], cf[6:9], cf[9:12])) @ C.transposed(); return Matrix.Translation(v(cf[:3])) @ r.to_4x4() @ Matrix.Scale(scale, 4)
def orient(at, x, y, z, k=1.0): r = Euler([math.radians(q) for q in (x, y, z)], "ZXY").to_matrix(); return put([*at, *[r[i][j] for i in range(3) for j in range(3)]], k)      # fromOrientation = Y, then X, then Z
def load(s):
    had = set(bpy.data.objects); bpy.ops.wm.obj_import(filepath=f"{OUT}/meshes/{s}.obj", forward_axis="NEGATIVE_Z", up_axis="Y"); new = list(set(bpy.data.objects) - had)
    for o in new: o.data.transform(o.matrix_world); o.matrix_world = Matrix.Identity(4)
    return new
def sheet(name, size, at, flat=True, glow_=0):
    m = bpy.data.materials.new(name); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]; t = m.node_tree.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(f"{OUT}/pictures/{name}.png"); m.node_tree.links.new(t.outputs[0], b.inputs["Base Color"]); b.inputs["Roughness"].default_value = .42 if flat else .7
    if glow_: m.node_tree.links.new(t.outputs[0], b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = glow_
    bpy.ops.mesh.primitive_plane_add(size=1, location=v(at)); o = bpy.context.object; o.scale = (*size, 1); o.data.materials.append(m)
    if not flat: o.rotation_euler = (math.radians(90), 0, 0)
    return o
if __name__ == "__main__":
    n = int(sys.argv[1]) if len(sys.argv) > 1 else 12; k = int(sys.argv[2]) if len(sys.argv) > 2 else 60; bpy.ops.wm.read_factory_settings(use_empty=True); W = json.load(open(OUT + "/workshop.json"))
    for name, cf, team in (("talonMenu", W["planes"]["yours"], 1), ("mantaMenu", W["planes"]["next"], 2)):
        for o in load(name):
            slot = o.name.split(".")[0].split("_")[2]
            if slot == "Rubber": bpy.data.objects.remove(o); continue
            o.data.materials.clear(); o.data.materials.append(mat(name[:-4], slot, team)); o.matrix_world = orient(cf["at"], *cf["orientation"], cf["scale"])
    wm = mat("workshop", "Baked", 1); pic = {"Wood": "workshop_bench", "Peg": "workshop_wall", "View": "workshop_window", "PrintA": "workshop_blueprint_talon", "PrintB": "workshop_blueprint_manta"}
    def flat(slot):
        m = bpy.data.materials.new(slot); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Roughness"].default_value = .42 if slot == "Wood" else .7
        if slot in pic:
            t = m.node_tree.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(f"{OUT}/pictures/{pic[slot]}.png"); m.node_tree.links.new(t.outputs[0], b.inputs["Base Color"])
            if slot == "View": m.node_tree.links.new(t.outputs[0], b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = .9
        else: b.inputs["Base Color"].default_value = (*srgb(*((70, 74, 76) if slot == "Frame" else (74, 47, 32))), 1)
        return m
    for o in load("workshop") + load("stand"):
        s, piece, slot = o.name.split(".")[0].split("_"); o.data.materials.clear(); o.data.materials.append(wm if slot == "Baked" else flat(slot)); o.scale = (1.1,) * 3 if s == "workshop" else (1, 1, 1)
    for q in W["places"]:
        if q["thing"] == "jar": M_ = put(q["cframe"]); bpy.ops.mesh.primitive_cylinder_add(vertices=40, radius=q["radius"], depth=q["height"]); o = bpy.context.object; o.matrix_world = M_ @ Matrix.Translation((0, 0, q["height"] / 2)); m = bpy.data.materials.new("j"); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = (*srgb(*q["color"]), 1); b.inputs["Roughness"].default_value = .15; o.data.materials.append(m)
    o = [q for q in bpy.data.objects if q.name.startswith("stand_")][0].copy(); bpy.context.scene.collection.objects.link(o); o.location = v((7.92, 0, -9.35))
    w = bpy.data.worlds.new("w"); bpy.context.scene.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (*srgb(30, 46, 78), 1); w.node_tree.nodes["Background"].inputs[1].default_value = .12
    for l in W["lights"]:
        d = bpy.data.lights.new(l["name"], "SPOT" if l["class"] == "SpotLight" else "AREA"); d.color = srgb(*l["color"]); d.energy = l["blender_watt"] * 1.21
        if d.type == "SPOT": d.spot_size = math.radians(l["Angle"]); d.spot_blend = .5; d.shadow_soft_size = .5
        else: d.shape = "RECTANGLE"; d.size, d.size_y = l["size"]
        o = bpy.data.objects.new("l", d); bpy.context.scene.collection.objects.link(o); o.location = v(l["at"]); o.rotation_euler = (v(l["aim"]) - v(l["at"])).to_track_quat("-Z", "Y").to_euler()
    c = W["camera"]; cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); cam.data.sensor_fit = "VERTICAL"; cam.data.angle = math.radians(c["FieldOfView"]); cam.location = v(c["eye"]); cam.rotation_euler = (v(c["look"]) - v(c["eye"])).to_track_quat("-Z", "Y").to_euler(); bpy.context.scene.collection.objects.link(cam); sc = bpy.context.scene; sc.camera = cam
    sc.render.engine = "CYCLES"; sc.cycles.samples = n; sc.cycles.use_denoising = True; sc.render.threads_mode = "FIXED"; sc.render.threads = 3; sc.render.resolution_x, sc.render.resolution_y, sc.render.resolution_percentage = 1920, 1080, k; sc.view_settings.view_transform = "AgX"; sc.view_settings.look = "AgX - Medium High Contrast"; sc.view_settings.exposure = .6; sc.render.filepath = work("proof_a.png"); bpy.ops.render.render(write_still=True)
