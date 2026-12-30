"""Puts a built figure (build.py) into a Blender scene: figure.load(dir, name, {joint: 4x4 matrix in Blender axes}).
As a program: python3 figure.py <figure> <dir> out.png [same options as look.py: --pose --cams --w --hh --jaw --face]"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../menu"))
import numpy as np
def material(d, name, tint=None):
    import bpy
    from common import M, srgb
    key = name + str(tint or "")
    if key in bpy.data.materials: return bpy.data.materials[key]
    m = M(key); uv = m.n("ShaderNodeUVMap"); uv.uv_map = "UVMap"; v = uv.outputs[0]; img = lambda k, data=True: m.image(f"{d}/{name}_{k}.png", v, "EXTEND", data).outputs[0]
    nm = m.n("ShaderNodeNormalMap"); nm.uv_map = "UVMap"; m.link(img("Normal"), nm.inputs[1]); col = m.image(f"{d}/{name}_Color.png", v, "EXTEND", False)
    if tint: col.image.alpha_mode = "CHANNEL_PACKED"; mix = m.n("ShaderNodeMix"); mix.data_type = "RGBA"; m.link(col.outputs[1], mix.inputs[0]); mix.inputs[6].default_value = srgb(*tint); m.link(col.outputs[0], mix.inputs[7]); col = mix.outputs[2]
    else: col = col.outputs[0]
    m.set(col=col, rough=img("Roughness"), metal=img("Metalness"), normal=nm.outputs[0]); return m.m
def load(d, name, W, glow=None, scale=1, power=1.8, tints=None):
    import bpy
    from common import mesh, M, srgb
    Z = np.load(f"{d}/{name}.npz"); out = []; glow = glow or {}
    for n in W:
        if n + ".v" not in Z: continue
        v, t, uv = Z[n + ".v"], Z[n + ".t"], Z[n + ".uv"]
        if n in glow:
            c = glow[n][1]; g = M(f"glow{c}{power}"); g.set(col=(0, 0, 0, 1), em=srgb(*c), ems=power); o = mesh(n, v * scale, t, True, g.m)
        else:
            o = mesh(n, v * scale, t, True, material(d, name, (tints or {}).get(n.split(":")[-1]))); u = o.data.uv_layers.new(name="UVMap"); u.data.foreach_set("uv", uv.astype(np.float32).ravel())
        o.matrix_world = W[n]; out.append(o)
    return out
if __name__ == "__main__":
    name, d, *rest = sys.argv[1:]; sys.argv = ["look.py", name] + rest
    src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "look.py")).read(); a, b = src.split('if __name__ == "__main__":'); g = {"__file__": __file__}; exec(a, g)
    b = b[b.index("    from common import *"):]; i, j = b.index("    for n, v, f, k in got:"), b.index("    st = getattr"); g["load"] = load; g["d"] = d; g["name"] = name
    b = b[:i] + '    S_ = getattr(fig, "SAME", {}); Zz = np.load(f"{d}/{name}.npz")\n    load(d, name, {n: Q @ W[n] for n in W if n not in S_}, getattr(fig, "GLOW", {}), tints=dict(Team=(200, 44, 38), Paint=(236, 228, 206), Stripe=(226, 218, 198), StripeMid=(226, 218, 198)) if hasattr(fig, "PLANE") else None)\n    for x, y in S_.items():\n        for o in load(d, name, {y: Q @ W[x]}): pass\n' + b[j:]
    import textwrap; exec(textwrap.dedent(b), g)
