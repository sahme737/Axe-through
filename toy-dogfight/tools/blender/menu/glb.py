"""The .obj files for upload as .glb, one file per model: Studio's Open Cloud tool takes glb, not obj.
   python3 glb.py <folder with .obj> <folder for .glb>       Names and UVs stay as they are; checked after writing.
   Everything is written turned half round: Studio turns a glb by 180 degrees when it takes it in, so there it faces as in the .obj."""
import math, os, sys
import bpy
from mathutils import Matrix

src, out = sys.argv[-2:]
os.makedirs(out, exist_ok=True)
AXES = dict(forward_axis="NEGATIVE_Z", up_axis="Y")


def boxes():
    found = {}
    for o in bpy.data.objects:
        if o.type == "MESH":
            pts = [o.matrix_world @ v.co for v in o.data.vertices]
            found[o.name] = [round(f(p[i] for p in pts), 3) for f in (min, max) for i in range(3)] + [len(o.data.loop_triangles) or len(o.data.polygons)]
    return found


for name in sorted(os.listdir(src)):
    if not name.endswith(".obj"):
        continue
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.wm.obj_import(filepath=os.path.join(src, name), use_split_objects=True, use_split_groups=False, **AXES)
    for o in bpy.data.objects:
        o.data.materials.clear()
        o.data.name = o.name  # Roblox may take either name
        o.matrix_world = Matrix.Rotation(math.pi, 4, "Z") @ o.matrix_world
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    before = boxes()
    path = os.path.join(out, name[:-4] + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_materials="NONE", export_animations=False)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=path)
    after = boxes()
    assert before.keys() == after.keys(), (name, before.keys() ^ after.keys())
    for k in before:
        assert all(abs(a - b) < 0.01 for a, b in zip(before[k][:6], after[k][:6])), (name, k, before[k], after[k])
    print("OK", name, len(after), os.path.getsize(path) // 1024, "KB")
