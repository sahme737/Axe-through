"""Rings, hoses, lampshades and vases for what the maps draw from straight pieces (src/shared/Round.luau finds those).
   lune run tools/harness/dump_rounds.luau build/rounds.json; python3 tools/blender/soft/round.py build/rounds.json <folder for round.glb>
One mesh for all that are alike (Round.off, the same sums here). Keeps the meshes that have ids already, so those stay good; writes round.glb with the
NEW ones only (or all: --all; --again line1,arc2: those once more), the lines for Config/Models (round.txt), Config/Rounds.luau and the shapes in soft.json for the previews."""
import json, math, os, re, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.abspath(HERE + "/../../.."); sys.path.insert(0, HERE)
from kit import finish

def off(kind, want, sig):
    if len(want) != len(sig): return math.inf
    if kind == "arc":
        if (want[0] == 1) != (sig[0] == 1): return math.inf
        return max(abs(want[0] - sig[0]) / (.06 if sig[1] < .05 else .02), abs(math.log(want[1] / sig[1])) / (.3 if sig[1] < .05 else .16))
    return max(abs(math.log(a / b)) / .16 if kind != "turn" and i == 0 else abs(a - b) / (.1 if kind == "turn" else .06) for i, (a, b) in enumerate(zip(want, sig)))

def grid(P, N, k, loop):
    """rows of k points -> one skin"""
    n = len(P) // k; T = []
    for i in range(n if loop else n - 1):
        for j in range(k): a, b = i * k + j, i * k + (j + 1) % k; c, d = (i + 1) % n * k + j, (i + 1) % n * k + (j + 1) % k; T += [(a, b, c), (b, d, c)]
    return P, N, T

def tube(C, r, k, loop=False):
    """a round cord along points, a little rounded at its ends"""
    C = np.array(C, float); m = len(C); R, cone = np.full(m, r), np.zeros(m)
    t = (np.roll(C, -1, 0) - np.roll(C, 1, 0)) if loop else np.gradient(C, axis=0); t /= np.linalg.norm(t, axis=1)[:, None]
    if not loop:
        a, b = t[0], t[-1]; C = np.vstack([C[0], C[0] + a * r * .12, C[1:-1], C[-1] - b * r * .12, C[-1]]); R = np.r_[r * .86, r, np.full(m - 2, r), r, r * .86]; t = np.vstack([a, a, t[1:-1], b, b]); cone = np.r_[-.7, 0, np.zeros(m - 2), 0, .7]
    u = np.array([0, 1., 0]) if abs(t[0][1]) < .9 else np.array([1., 0, 0]); U = []
    for d in t: u = u - d * (u @ d); u /= np.linalg.norm(u); U.append(u.copy())
    U = np.array(U); W = np.cross(t, U)
    if loop:                                                        # what the frame has turned by the time it is back is spread over the way
        e = U[-1] - t[0] * (U[-1] @ t[0]); w = math.atan2(e @ W[0], e @ U[0]); f = -w * np.arange(m) / m; U, W = U * np.cos(f)[:, None] + W * np.sin(f)[:, None], W * np.cos(f)[:, None] - U * np.sin(f)[:, None]
    P, N = [], []
    for c, r_, d, uu, ww, q in zip(C, R, t, U, W, cone):
        for j in range(k): a = math.tau * j / k; o = uu * math.cos(a) + ww * math.sin(a); P.append(c + o * r_); N.append(o * math.sqrt(1 - q * q) + d * q)
    P, N, T = grid(P, N, k, loop)
    if not loop:
        for row, d in ((0, -t[0]), (len(C) - 1, t[-1])): i = len(P); P += [P[row * k + j] for j in range(k)]; N += [d] * k; T += [(i, i + j, i + j + 1) for j in range(1, k - 1)]
    return P, N, T

def line(pts, loop, bend):
    """the corners of a path made round, as far as the halves of its sides allow"""
    Q = [np.array(x, float) for x in pts]; m = len(Q); out = [] if loop else [Q[0]]
    for i in range(m) if loop else range(1, m - 1):
        a, b, c = Q[i - 1], Q[i], Q[(i + 1) % m]; la, lc = np.linalg.norm(a - b), np.linalg.norm(c - b); cut = min(la, lc) * .499; A, D = b + (a - b) / la * cut, b + (c - b) / lc * cut
        w = math.acos(np.clip((b - a) @ (c - b) / la / lc, -1, 1)); n = max(1, math.ceil(w / bend))
        for s in range(n + 1):
            f = s / n; x = (1 - f) ** 2 * A + 2 * f * (1 - f) * b + f * f * D
            if not out or np.linalg.norm(x - out[-1]) > 1e-3: out.append(x)
    if not loop: out.append(Q[-1])
    elif np.linalg.norm(out[0] - out[-1]) < 1e-3: out.pop()
    return out

def turned(sig, k=22):
    """solid, foot at 0, one unit high and wide; the profile a smooth line through the widths, cut flat at both ends"""
    n = len(sig); y = (np.arange(n) + .5) / n; a, b = np.clip(sig[0] + (sig[0] - sig[1]) * .5, .6 * sig[0], 1.06), np.clip(sig[-1] + (sig[-1] - sig[-2]) * .5, .3 * sig[-1], 1.06); e = .02
    ys = np.r_[0, e, y, 1 - e, 1]; rs = np.maximum(np.r_[a - e, a, sig, b, b - e], .01); dr = np.gradient(rs, ys); P, N = [], []
    for i, (yy, r) in enumerate(zip(ys, rs)):
        for j in range(k): w = math.tau * j / k; q = np.array([math.cos(w), -1.2 if i == 0 else 1.2 if i == len(ys) - 1 else -dr[i] if 1 < i < len(ys) - 2 else -(rs[2] - rs[1]) / (ys[2] - ys[1]) if i == 1 else -(rs[-2] - rs[-3]) / (ys[-2] - ys[-3]), math.sin(w)]); P.append((math.cos(w) * r, yy, math.sin(w) * r)); N.append(q / np.linalg.norm(q))
    P, N, T = grid(P, N, k, False)
    for row, d in ((0, -1), (len(ys) - 1, 1)): i = len(P); P += [P[row * k + j] for j in range(k)]; N += [(0, d, 0)] * k; T += [(i, i + j, i + j + 1) for j in range(1, k - 1)]
    return P, N, T

def crest(r, a, arms=5):
    curl = (.5 + .5 * math.cos(arms * a + 11 * r ** .8)) ** 3; return (.55 * math.exp(-((r - .82) / .16) ** 2) + .4 * curl * math.sin(math.pi * min(r, 1)) ** .7) * (1 - max(r, 0) ** 14)

def foam(arms=5, k=26):
    """the white on those curls: along each a long and a short streak, thin at both ends"""
    P, N, T = [], [], []
    for arm in range(arms):
        for lo, hi, w, late in ((.2, .72, .02, 0), (.8, .97, .012, 0), (.34, .9, .007, .16)):
            lo, hi = lo + .03 * (arm * 2 % 5) / 4, hi - .05 * (arm * 3 % 5) / 4
            for i in range(k + 1):
                t = i / k; r = lo + (hi - lo) * t; a = (math.tau * arm - 11 * r ** .8) / arms + late; wide = w * math.sin(math.pi * t) ** .6 * (1 + .35 * math.sin(t * 19 + arm))
                for side in (-1, 1): q = r + side * wide; P.append((math.cos(a) * q, crest(q, a) + .05, math.sin(a) * q)); N.append((0, 1, 0))
                if i: b = len(P) - 4; T += [(b, b + 1, b + 2), (b + 1, b + 3, b + 2)]
    return P, N, T

def whirl(k=80, rows=16):
    """water going round and in: a flat funnel, curls standing on it"""
    q = lambda r, a: np.array((math.cos(a) * r, crest(r, a), math.sin(a) * r)); P, N = [], []
    for i in range(rows):
        r = .06 + .94 * i / (rows - 1)
        for j in range(k): a = math.tau * j / k; P.append(q(r, a)); d = np.cross(q(r, a + .01) - q(r, a - .01), q(min(r + .01, 1), a) - q(r - .01, a)); N.append(d / np.linalg.norm(d) * (1 if d[1] > 0 else -1))
    return grid(P, N, k, False)

def shape(kind, sig):
    if kind == "whirl": return whirl()
    if kind == "foam": return foam()
    if kind == "turn": return turned(sig)
    if kind == "arc":
        turn, r = sig; loop = turn == 1; n = max(4, math.ceil(turn * (44 if r > .1 else 40 if r > .03 else 36))); a = np.linspace(0, math.tau * turn, n + 1); a = a[:-1] if loop else a; return tube(np.column_stack([np.cos(a), a * 0, -np.sin(a)]), r, 10 if r > .1 else 6 if r > .03 else 5, loop)
    return tube(line(np.array(sig[1:]).reshape(-1, 3), kind == "loop", math.radians(9 if sig[0] > .025 and len(sig) < 40 else 14)), sig[0], 10 if sig[0] > .025 else 6, kind == "loop")

def main():
    src, out = sys.argv[1:3]; path = ROOT + "/src/shared/Config/Rounds.luau"; soft = json.load(open(HERE + "/soft.json")); ids = dict(re.findall(r'soft_round_(\w+) = "([^"]*)"', open(ROOT + "/src/shared/Config/Models.luau").read()))
    old = {k: (kind, [float(x) for x in re.findall(r"-?[\d.]+", s)]) for k, kind, s in re.findall(r'(\w+) = \{\s*kind = "(\w+)",\s*sig = \{([^}]*)\}', open(path).read())}
    again = sys.argv[sys.argv.index("--again") + 1].split(",") if "--again" in sys.argv else []; have = {} if "--all" in sys.argv else {k: v for k, v in old.items() if ids.get(k)}; new = list(again)
    def big(g):                                                          # a hook, a thin wire: nobody sees its corners, and every mesh costs loading time
        P = np.array(g["path"]); s = max(np.ptp(P, axis=0).max(), 2 * max([q[0] for q in g["shape"]] or [0])); return s > 5 and (g["kind"] == "turn" or g["radius"] > (.4 if s > 60 else .14))
    want = [(w["wish"]["kind"], w["wish"]["sig"]) for w in json.load(open(src)) if w.get("wish") and not w.get("set") and big(w["group"])]
    if "whirl" not in have: have["whirl"] = ("whirl", []); new.append("whirl")
    if "foam" not in have: have["foam"] = ("foam", []); new.append("foam")
    for kind, sig in sorted(want, key=lambda t: (t[0], len(t[1]), t[1])):
        if any(q == kind and off(kind, sig, s) < .8 for q, s in have.values()): continue
        n = 1
        while f"{kind}{n}" in have: n += 1
        have[f"{kind}{n}"] = (kind, sig); new.append(f"{kind}{n}")
    home = [(w["wish"]["kind"], w["wish"]["sig"]) for w in json.load(open(src)) if w.get("wish") and not w.get("set") and w["map"] == "House" and big(w["group"])]
    first = {min((off(kind, sig, s), k) for k, (q, s) in have.items() if q == kind)[1] for kind, sig in home}  # the house is waited for: only what it needs loads with the soft kit
    r = lambda a: [round(float(x), 4) for x in np.asarray(a).ravel()]; f = lambda x: f"{x:.4f}".rstrip("0").rstrip("."); lines, table, KIT = [], [], {}
    for k in [k for k in soft if k.startswith("soft_round_")]: del soft[k]
    for name, (kind, sig) in have.items():
        P, N, T = shape(kind, sig); P = np.array(P); lo, hi = P.min(0), P.max(0); s, c = hi - lo, (lo + hi) / 2; V, M, T = finish(P, N, T)
        soft["soft_round_" + name] = dict(p=r(V), n=r(M), i=T.ravel().tolist()); KIT[name] = (V * s, M / s / np.linalg.norm(M / s, axis=1)[:, None], T, s)  # the previews want the unit cube, the glb its true proportions
        table.append(f'\t{name} = {{ kind = "{kind}", sig = {{ {", ".join(f(x) for x in sig)} }}, size = v3({", ".join(map(f, s))}), center = v3({", ".join(map(f, c))}) }},')
        lines.append(f'\tsoft_round_{name} = {{ set = "{"soft" if name in first else "rounds"}", piece = "round", slot = "{name}", size = v3({", ".join(f(x * 4) for x in s)}), center = v3(0, 0, 0) }},')
    open(path, "w").write('--!strict\n-- Written by tools/blender/soft/round.py: the meshes for rings, hoses and shades (Shared/Round), in units of Round.describe.\nlocal v3 = Vector3.new\n\nreturn {\n' + "\n".join(table) + '\n} :: { [string]: { kind: string, sig: { number }, size: Vector3, center: Vector3 } }\n')
    json.dump(soft, open(HERE + "/soft.json", "w"), separators=(",", ":")); os.makedirs(out, exist_ok=True); kept = [f"\t{k} = {{ {v} }}," for k, v in re.findall(r'^\t(soft_(?!round)\w+) = \{ (set = .*?) \},$', open(ROOT + "/src/shared/Config/Models.luau").read(), re.M)]; open(out + "/round.txt", "w").write("\n".join(kept + lines) + "\n")
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for name in new:
        V, N, T, s = KIT[name]; turn = np.array([-1, 1, -1]); key = "soft_round_" + name; m = bpy.data.meshes.new(key); m.from_pydata([(x, -z, y) for x, y, z in V * turn * 4], [], T.tolist()); m.validate(); m.polygons.foreach_set("use_smooth", [True] * len(m.polygons)); uv = m.uv_layers.new(name="UVMap"); W = V / s
        for p in m.polygons:
            g = N[list(p.vertices)].sum(0); a = int(np.argmax(np.abs(g))); u, v = [(2, 1), (0, 2), (0, 1)][a]
            for li, vi in zip(p.loop_indices, p.vertices): uv.data[li].uv = (W[vi][u] + .5, W[vi][v] + .5)
        m.normals_split_custom_set_from_vertices([(x, -z, y) for x, y, z in N * turn]); m.update(); bpy.context.scene.collection.objects.link(bpy.data.objects.new(key, m))
    bpy.ops.export_scene.gltf(filepath=out + "/round.glb", export_format="GLB", export_yup=True, export_materials="NONE", export_animations=False)
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=out + "/round.glb")
    for name in new: assert len(bpy.data.objects["soft_round_" + name].data.polygons) == len(KIT[name][2]), name
    print(len(have), "round meshes,", len(new), "new, for", len(want), "things; triangles:", {k: len(v[2]) for k, v in KIT.items()})
if __name__ == "__main__": main()
