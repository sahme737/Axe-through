"""Measures the uploaded planes where stickers and paint patterns lie, so that the game can lay them flush (Paints.luau).
lune run tools/harness/dump_places.luau places.json && python3 jets.py <meshes> <textures> <build dir>
python3 surface.py places.json <build dir> src/shared/Config/Surfaces.luau"""
import json, math, sys, numpy as np
places, src, out = sys.argv[1:]; P = json.load(open(places)); JETS = ("talon", "manta", "grizzly", "arrow", "saucer"); FROM, STEP, COUNT = -6., .2, 51
def tris(n, pieces):
    Z = np.load(f"{src}/{n}.npz"); return np.concatenate([Z[k[:-2] + ".v"][Z[k]] for k in Z.files if k.endswith(".t") and k.startswith(pieces)]).astype(float)
def cast(T, o, d, reach):
    """how far out along d the outermost surface lies, seen from `reach` away; nan where there is none"""
    a, e1, e2, r = T[:, 0], T[:, 1] - T[:, 0], T[:, 2] - T[:, 0], []; h = np.cross(-d, e2); det = (e1 * h).sum(1); ok = np.abs(det) > 1e-9; det = np.where(ok, det, 1)
    for q in o:
        s = q + d * reach - a; u = (s * h).sum(1) / det; g = np.cross(s, e1); v = (g @ -d) / det; t = (e2 * g).sum(1) / det; m = ok & (u >= -1e-6) & (v >= -1e-6) & (u + v <= 1 + 1e-6) & (t > 0) & (t < reach * 2); r.append(reach - t[m].min() if m.any() else np.nan)
    return np.array(r)
def fit(T, c, size):
    """height over the canvas as a + bx + cz + dx2 + ez2 + fxz; what stands on it (guns, a cowling) does not count"""
    c = np.array(c); R = c[3:].reshape(3, 3); g = np.linspace(-.6, .6, 13) * size; x, z = [q.ravel() for q in np.meshgrid(g, g)]; h = cast(T, c[:3] + x[:, None] * R[:, 0] + z[:, None] * R[:, 2], R[:, 1], .9)
    m = ~np.isnan(h) & (np.hypot(x, z) < .6 * size); w = m.copy(); A = np.stack([x * 0 + 1, x, z, x * x, z * z, x * z], 1)
    for _ in range(6): k = np.linalg.lstsq(A[w], h[w], rcond=None)[0]; r = np.abs(A @ k - h); w = m & (r < max(.03, 2.5 * np.sqrt((r[w] ** 2).mean())))
    return k, r[w].max(), 1 - w.sum() / (np.hypot(x, z) < .6 * size).sum()
def rounds(T, y0):
    """radius and height of the middle of the body every STEP from nose to tail; 0 where it is not round"""
    R, Y = [], []
    for z in FROM + STEP * np.arange(COUNT):
        a = np.radians(np.arange(0, 360, 10)); d = np.stack([np.sin(a), np.cos(a), 0 * a], 1); r = np.array([cast(T, [(0, y0, z)], q, 4)[0] for q in d]); w = ~np.isnan(r); x, y, k = r * np.sin(a), r * np.cos(a), (0, 0, 0)
        if w.sum() < 30: R.append(0); Y.append(0); continue
        for _ in range(6):
            k = np.linalg.lstsq(np.stack([2 * y, x * 0 + 1], 1)[w], (x * x + y * y)[w], rcond=None)[0]; q = np.sqrt(max(k[1] + k[0] ** 2, 1e-6)); e = np.abs(np.hypot(x, y - k[0]) - q); w = ~np.isnan(r) & (e < max(.045, 2.2 * np.nanmedian(e)))
        good = w.sum() >= 24 and e[w].max() < .07; R.append(q if good else 0); Y.append(k[0] + y0 if good else 0)
    return R, Y
num = lambda a: "{ " + ", ".join(f"{x:.3f}".rstrip("0").rstrip(".").replace("-0", "-0") or "0" for x in np.round(a, 3) + 0.0) + " }"
# where the shark's face and the flames go: x and y of a line along the plane, z, degrees from straight up, size
FACE = dict(sprout=(0, 0, -2.15, 84, 1.25), dart=(0, 0, -2.75, 84, .8), bumble=(0, .1, -1.95, 79, .95), loop=(0, 0, -.95, 72, 1.0), comet=(0, 0, -3.1, 86, .85), mallard=(0, 0, -2.3, 88, 1.15), talon=(0, 0, -4.1, 82, .8), manta=(.85, 0, -1.55, 18, .95), grizzly=(0, 0, -3.0, 84, .95), arrow=(0, 0, -4.9, 82, .62), saucer=(.56, .2, -2.75, 0, 1.05, 1))
FLAMES = dict(sprout=[(0, 0, -1.85, 32, 1.3), (0, 0, -1.85, 84, 1.3)], dart=[(0, 0, -2.3, 34, .95), (0, 0, -2.6, 84, .85)], bumble=[(0, .1, -1.0, 38, 1.5), (0, .1, -1.1, 78, 1.3)], loop=[(0, 0, -.9, 38, 1.0), (0, 0, -.9, 80, 1.0)], comet=[(0, 0, -2.0, 28, 1.0), (0, 0, -2.0, 94, .8)],
              mallard=[(0, 0, -2.15, 42, 1.1), (0, 0, -2.15, 92, 1.1)], talon=[(0, 0, -4.2, 74, .9)], manta=[(.85, 0, -1.3, 14, 1.1)], grizzly=[(0, 0, -2.9, 40, .9), (0, 0, -2.9, 92, .9)], arrow=[(0, 0, -4.7, 70, .8)], saucer=[(1.1, .2, -3.35, 8, 1.1)])
# where a paint's pattern goes on a jet, on its painted panels and clear of the wing sticker: x, y, z, degrees from straight up (180: underneath), size, on the wing or the body
PAINT = dict(talon=[(2, 0, .75, 0, 1.05, "wing"), (.72, 0, .55, 0, .8, "body"), (2, 0, .75, 180, 1.05, "wing")], grizzly=[(1.42, 0, -.33, 0, .95, "wing"), (1.2, .9, 1.62, 25, .62, "body"), (2.0, 0, .1, 180, .9, "wing")],
             arrow=[(1.12, 0, 1.5, 0, .62, "wing"), (2.05, 0, .85, 15, .66, "body"), (2.05, 0, .85, 165, .66, "body")], manta=[(3.25, 0, 1.5, 0, .95, "wing"), (.68, 0, 1.75, 0, .75, "body"), (2.7, 0, .4, 180, .95, "wing")], saucer=[(2.3, .3, -2.15, 0, .7, "body")])
def patch(T, x0, y0, z, turn, size, flat=0):
    """a canvas on the right cheek: where, which way is out, size, curve; Z of it runs along the plane"""
    o, up = np.array([x0, y0, z]), np.array([math.sin(math.radians(turn)), math.cos(math.radians(turn)), 0.])
    for _ in range(4):
        h = cast(T, [o], up, 3)[0]; c = o + up * h; Z = np.array([1., 0, 0] if flat else [0, 0, 1.]); Z -= up * (Z @ up); Z /= np.linalg.norm(Z); X = np.cross(up, Z); k, off, bare = fit(T, np.concatenate([c, np.stack([X, up, Z], 1).ravel()]), size); n = up - X * k[1] - Z * k[2]; o = c + up * k[0] - n / np.linalg.norm(n) * .3; up = n / np.linalg.norm(n)
    return "{ at = " + num(c) + ", up = " + num(up) + f", size = {size}, curve = " + num(k) + (", across = true" if flat else "") + " }", off, bare
def spine(T):
    """height of the back along the middle, and how far it falls 0.2 to the side; 0 where it is too steep for a stripe or not there"""
    z = FROM + STEP * np.arange(COUNT); up = np.array([0., 1, 0]); h, s, t = [cast(T, np.stack([0 * z + x, 0 * z, z], 1), up, 4) for x in (.004, .2, -.2)]; d = h - (s + t) / 2; ok = ~np.isnan(h + d) & (d < .12); return np.where(ok, h, 0), np.where(ok, np.maximum(d, 0), 0)
L = ["--!strict", "-- Made by tools/blender/smooth/surface.py: how the uploaded planes curve where stickers and paint patterns lie. Do not edit.",
     "-- spots: the canvases of the right wing in the order PlaneModel makes them, height = a + bx + cz + dx2 + ez2 + fxz, on top and underneath.",
     "-- back, shoulder: how high the back is along its middle, and how far it falls 0.2 to the side; 0: no stripe there.", "-- face, flames: canvases on the right side of the nose for the shark and the flames.", "-- paint: canvases on the right half of a jet for the pattern of a paint.", "-- radius, middle: the body from From towards the tail, every Step; 0 where it is not round.", "return {", f"\tFrom = {FROM},", f"\tStep = {STEP},", "\tPlanes = {"]
for n in sorted(P):
    p = P[n]; jet = n in JETS; L.append(f"\t\t{n} = {{"); L.append("\t\t\tspots = {")
    for i, s in enumerate(p["spots"]):
        if i % 2 == 0: continue
        T = tris(n, (s["piece"],) + (("fuselage",) if jet else ())); top, under = fit(T, s["cf"], s["size"]), fit(T, s["under"], s["size"]); L.append(f"\t\t\t\t{{ top = {num(top[0])}, under = {num(under[0])} }},"); print(n, "top off %.3f, %d%% covered" % (top[1], top[2] * 100), "| under %.3f, %d%%" % (under[1], under[2] * 100))
    L.append("\t\t\t},")
    T = tris(n, ("fuselage", "engine", "wingR") if jet else ("fuselage", "engine")); face = patch(T, *FACE[n]); fire = [patch(T, *q) for q in FLAMES[n]]; print("   face, flames off", *["%.3f %d%%" % (q[1], q[2] * 100) for q in [face] + fire])
    L += [f"\t\t\tface = {face[0]},", "\t\t\tflames = { " + ", ".join(q[0] for q in fire) + " },"]
    if n in PAINT:
        L.append("\t\t\tpaint = {")
        for q in PAINT[n]: r, off, bare = patch(tris(n, ("wingR", "engine", "fuselage", "tail")), *q[:5]); L.append("\t\t\t\t" + r[:-2] + f', on = "{q[5]}" }},'); print("   paint", q, "off %.3f, %d%%" % (off, bare * 100))
        L.append("\t\t\t},")
    if jet: B, D = spine(tris(n, ("fuselage",)))
    else: B, D = spine(tris(n, ("fuselage", "engine")))
    L += [f"\t\t\tback = {num(B)},", f"\t\t\tshoulder = {num(D)},"]
    if not jet: R, Y = rounds(tris(n, ("fuselage", "engine")), p["hull"]["center"][1]); L += [f"\t\t\tradius = {num(R)},", f"\t\t\tmiddle = {num(Y)},"]
    L.append("\t\t},")
open(out, "w").write("\n".join(L + ["\t},", "}"]) + "\n")
