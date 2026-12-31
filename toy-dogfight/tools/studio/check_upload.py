#!/usr/bin/env python3
"""Is the upload folder complete and up to date? Run it before anybody uploads:  python3 tools/studio/check_upload.py [upload folder]
Every empty slot of assets/ids.json has its file, no file is left over from an older version, every mesh has the size and place that
Config/Models says, pictures have the size assets/skins.json says, nothing is over a limit of Roblox. Changes nothing; ends with OK or fails."""
import json, os, re, struct, sys
import numpy as np
from PIL import Image
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../..")); UP = sys.argv[1] if len(sys.argv) > 1 else "/mnt/project-files/ToyDogfight/upload"
TRIS, BYTES, PIXELS = 20000, 20 * 2 ** 20, 4096  # per mesh; per file; Roblox draws no more than this
FIRST = {"talon", "talonMenu", "manta", "mantaMenu", "arrow", "arrowMenu", "grizzly", "grizzlyMenu", "workshop", "stand"}  # uploaded on 29 December
ids = json.load(open(f"{ROOT}/assets/ids.json")); plan = {k: v for k, v in json.load(open(f"{ROOT}/assets/skins.json")).items() if k != "//"}
models = open(f"{ROOT}/src/shared/Config/Models.luau").read(); listed = open(f"{UP}/LIST.md").read() if os.path.exists(f"{UP}/LIST.md") else ""
num = lambda t: np.array([float(x) for x in t.split(",")])
slots = {k: (num(a), num(b)) for k, a, b in re.findall(r"^\t(\w+) = \{ set = .*?size = v3\(([^)]*)\), center = v3\(([^)]*)\)", models, re.M)}
bad, seen, shapes = [], {}, {}
def folder(name):
    d = f"{UP}/{name}"
    if not os.path.isdir(d): bad.append(f"{name}: no such folder"); return []
    return sorted(f for f in os.listdir(d) if os.path.isfile(f"{d}/{f}") and f != "MODELS.txt")
def glb(path):
    b = open(path, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); base = 28 + n; out = {}
    def read(i):
        a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; w = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[a["type"]]
        return np.frombuffer(b, {5126: "<f4", 5123: "<u2", 5125: "<u4"}[a["componentType"]], a["count"] * w, base + v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, w)
    for q in j["nodes"]:
        if "mesh" not in q: continue
        P = j["meshes"][q["mesh"]]["primitives"]; p = P[0]["attributes"]; out[q["name"]] = (read(p["POSITION"]) * q.get("scale", [1, 1, 1]) + q.get("translation", [0, 0, 0]), sum(j["accessors"][k["indices"]]["count"] // 3 for k in P), read(p["TEXCOORD_0"]) if "TEXCOORD_0" in p else None, len(P))
        if "rotation" in q or "matrix" in q: bad.append(f"{path}: {q['name']} is turned in the file")
    return out
def heavy(name, f):
    if not 0 < os.path.getsize(f"{UP}/{name}/{f}") < BYTES: bad.append(f"{name}/{f}: {os.path.getsize(f'{UP}/{name}/{f}')} bytes")
def meshes(name, sets, count=True):
    files = [f for f in folder(name) if f.endswith(".glb")]; total = 0
    for f in files:
        heavy(name, f)
        if sets is not None and f[:-4] not in sets: bad.append(f"{name}/{f}: left over, no slot uses it")
        for key, (v, tris, uv, prims) in glb(f"{UP}/{name}/{f}").items():
            total += 1
            if key not in slots: bad.append(f"{name}/{f}: the game has no {key}"); continue
            if count:
                if key in seen: bad.append(f"{key} is in {seen[key]} and in {name}/{f}")
                seen[key] = f"{name}/{f}"; same = shapes.setdefault(v.astype("f4").tobytes() + (b"" if uv is None else uv.tobytes()), key)
                if same != key: bad.append(f"{key} and {same} are the same mesh: Roblox gives one id for both, paste_ids.py refuses that")
            if tris > TRIS: bad.append(f"{key}: {tris} triangles")
            if prims != 1: bad.append(f"{key}: {prims} pieces in one mesh")
            size, at = slots[key]; v = v / (4 if key.startswith("soft_") and not key.startswith("soft_round") else 1); lo, hi = v.min(0), v.max(0); mid = (lo + hi) / 2 * (-1, 1, -1)  # files stand turned half round, Studio turns them back
            if np.abs(np.maximum(hi - lo, .05) - size).max() > .02 or np.abs(mid - at).max() > .02: bad.append(f"{key}: old mesh, or old line in Config/Models (size {np.round(hi - lo, 2)} for {size})")
            skin = next((s for s, q in plan.items() if f[:-4] in q.get("cells", {})), None)
            if skin and uv is not None:
                x, y, w, h = np.array(plan[skin]["cells"][f[:-4]]) / np.tile(plan[skin]["size"], 2)
                if uv[:, 0].min() < x - .001 or uv[:, 0].max() > x + w + .001 or uv[:, 1].min() < y - .001 or uv[:, 1].max() > y + h + .001: bad.append(f"{key}: made before its set shared the picture {skin}")
    return len(files), total
def pictures(name, want):
    files = [f for f in folder(name) if f.endswith(".png")]
    for f in files:
        heavy(name, f)
        if f[:-4] not in want: bad.append(f"{name}/{f}: left over, no slot uses it"); continue
        with Image.open(f"{UP}/{name}/{f}") as im:
            try: im.load()
            except Exception as e: bad.append(f"{name}/{f}: broken ({e})")
            if max(im.size) > PIXELS: bad.append(f"{name}/{f}: {im.size} pixels")
            if want[f[:-4]] and im.width not in want[f[:-4]]: bad.append(f"{name}/{f}: {im.width} wide, not {want[f[:-4]]}")
    for w in want:
        if w + ".png" not in files: bad.append(f"{name}/{w}.png is missing")
    return len(files)
def replaced(name, now, ending=""):
    for f in (f for f in folder(name) if f.endswith(ending)):
        row = re.search(rf"\| {name}/{re.escape(f)} \| `(\w+)` \| (\d+) \|", listed)
        if not row: bad.append(f"LIST.md does not say which id {name}/{f} replaces"); continue
        if row[1] != f[:-4] or f[:-4] not in now: bad.append(f"{name}/{f}: LIST.md calls it {row[1]}")
        elif now[row[1]].rsplit("/", 1)[-1] != row[2]: print(f"  {row[1]}: already has a new id")

mine = {q for s, v in plan.items() if "size" in v for q in v.get("cells", [s])} | {"cloth"}; every = {s for s in ids["meshes"] if s not in FIRST}; smooth = every - mine - {"soft"}
def size(s, k): w = plan.get(s, {}).get("size"); return None if not w else [w[0] if k == "Color" or k[0] in plan[s].get("full", "") else w[0] // 2]
furn = {f"{s}_{k}": size(s, k) for s, m in ids["textures"].items() if "size" in plan.get(s, {}) for k in m}
figs = {f"{s}_{k}": [1024] if k in ("Color", "Normal") else [512, 64] for s, m in ids["textures"].items() if s in smooth for k in m}
jets = {f"{s}_{k}": [512, 1024] if k == "Normal" else [512] for s in ("talon", "manta", "arrow", "grizzly") for k in ("Normal", "Roughness", "Metalness")}
rows = [("soft_test", *meshes("soft_test", {"soft_test"}, False), 0), ("soft", *meshes("soft", {"soft", "round"}), pictures("soft", {}))]
rows += [("furniture", *meshes("furniture", mine), pictures("furniture", furn)), ("smooth", *meshes("smooth/models", smooth), pictures("smooth/textures", figs))]
rows += [("pictures_v3", 0, 0, pictures("pictures_v3", {k: None for k in ("general", "poster_toystorm", "poster_battle")})), ("jets_small", 0, 0, pictures("jets_small", jets))]
rows += [("logo", 0, 0, pictures("logo", {"logo": [1024], "logo_letters": [1024]}))]
rows += [("fixes_3", 0, 0, pictures("fixes_3", {"shaft": [256]}))]  # light in the air: nothing may be left at its rim
with Image.open(f"{UP}/fixes_3/shaft.png") as im:
    q = np.asarray(im)
    if im.mode != "RGBA" or q[..., :3].min() < 255 or max(q[0, :, 3].max(), q[-1, :, 3].max(), q[:, 0, 3].max(), q[:, -1, 3].max()): bad.append("fixes_3/shaft.png: not white, or something is left at its rim")
if "| fixes_3/shaft.png | `shaft` |" not in listed: bad.append("LIST.md does not name fixes_3/shaft.png")
# fixes_1: files of other folders once more, those that changed after the first upload (LIST.md says what each one replaces)
def shape(v): return np.sort(v, 0)[[0, -1]]
def batch(name, homes):
    """files of other folders once more, or in part, with the id each one replaces; what homes does not know belongs to somebody else"""
    keys, files = [], [f for f in folder(name) if f in homes or os.path.exists(f"{UP}/furniture/{f}")]
    for f in files:
        heavy(name, f); home = homes.get(f, f"furniture/{f}"); got = {f[:-4]: None}
        if f.endswith(".glb"):
            whole, got = glb(f"{UP}/{home}"), glb(f"{UP}/{name}/{f}")
            for key, (v, *_) in got.items():
                if key not in whole or np.abs(shape(v) - shape(whole[key][0])).max() > .001: bad.append(f"{name}/{f}: {key} is not the mesh of {home}")
        elif open(f"{UP}/{name}/{f}", "rb").read() != open(f"{UP}/{home}", "rb").read(): bad.append(f"{name}/{f} is not the picture in furniture")
        for key in got:
            keys.append(key)
            if not re.search(rf"\| {name}/{re.escape(f)} \| `{key}` \| (\d+|new) \|", listed): bad.append(f"LIST.md does not say which id {key} of {name} replaces")
    rest = [f for f in folder(name) if f not in files]; n = sum(f.endswith(".glb") for f in files); p = len(files) - n
    for f in rest: heavy(name, f)
    if rest: print(f"  {name}: {len(rest)} more files that are not in furniture or soft, such as {rest[0]}: size checked only")
    return set(keys), (name, n, len(keys) - p, p)
later, row2 = batch("fixes_2", {"round_2.glb": "soft/round.glb"})  # newer than fixes_1
fix = folder("fixes_1"); heavier = [heavy("fixes_1", f) for f in fix]; n = 0
for f in (f for f in fix if f.endswith(".glb")):
    home = "soft/round.glb" if f == "round.glb" else "furniture/halls.glb" if f == "halls_pyramid.glb" else f"furniture/{f}"; whole = glb(f"{UP}/{home}")
    for key, (v, *_) in glb(f"{UP}/fixes_1/{f}").items():
        n += 1
        if key not in later and (key not in whole or np.abs(shape(v) - shape(whole[key][0])).max() > .001): bad.append(f"fixes_1/{f}: {key} is not the mesh of {home}")
        old = re.search(rf"\| fixes_1/{re.escape(f)} \| `{key}` \| (\d+|new) \|", listed); now = ids["meshes"].get(key.split("_")[0], {}).get(key, "")
        if not old: bad.append(f"LIST.md does not say which id {key} replaces")
        elif now and now.rsplit("/", 1)[-1] != old[1]: print(f"  {key}: already has a new id")
for f in (f for f in fix if f.endswith(".png")):
    if f[:-4] not in later and open(f"{UP}/fixes_1/{f}", "rb").read() != open(f"{UP}/furniture/{f}", "rb").read(): bad.append(f"fixes_1/{f} is not the picture in furniture")
rows += [("fixes_1", sum(f.endswith(".glb") for f in fix), n, sum(f.endswith(".png") for f in fix)), row2]
replaced("fixes_1", {f"{s}_{k}": v for s, m in ids["textures"].items() for k, v in m.items()}, ".png"); replaced("pictures_v3", ids["pictures"]); replaced("jets_small", {f"{s}_{k}": v for s, m in ids["textures"].items() for k, v in m.items()})
# and in fixes_2 the planes, the workshop and the bosses with darker metal, as tools/blender/metal.py makes them
sys.dont_write_bytecode = True; sys.path.insert(0, f"{ROOT}/tools/blender"); import metal
for s in metal.SOURCE:
    for i, (k, made) in enumerate(zip(("Color", "Metalness"), metal.calm(*metal.pair(UP, s)))):
        f = f"{s}_{k}.png"; here = os.path.exists(f"{UP}/fixes_2/{f}")
        if here == (i == 0 and s in metal.DARK): bad.append(f"fixes_2/{f}: {'left over' if here else 'missing'}")
        elif here:
            if Image.open(f"{UP}/fixes_2/{f}").tobytes() != made.tobytes(): bad.append(f"fixes_2/{f} is old: run tools/blender/metal.py again")
            if not re.search(rf"\| fixes_2/{f} \| `{s}_{k}` \| \d+ \|", listed): bad.append(f"LIST.md does not say which id fixes_2/{f} replaces")
for s in every:
    for k in ids["meshes"][s]:
        if k not in seen: bad.append(f"{k}: no file has this mesh")
print(f"{'folder':<13}{'.glb':>6}{'meshes':>8}{'pictures':>10}")
for r in rows + [("together", *(sum(r[i] for r in rows if r[0] not in ("fixes_1", "fixes_2", "fixes_3")) for i in (1, 2, 3)))]: print(f"{r[0]:<13}{r[1]:>6}{r[2]:>8}{r[3]:>10}")
steps = open(f"{ROOT}/tools/studio/STEPS.md").read()
for n, g, m, p in rows:
    if not re.search(rf"\| `{n}/?` \| {g or '-'} \| {m or '-'} \| {p or '-'} \|", steps): bad.append(f"STEPS.md has other numbers for {n}")
if bad: print("\n".join("NOT OK  " + b for b in bad)); sys.exit(1)
print("OK")
