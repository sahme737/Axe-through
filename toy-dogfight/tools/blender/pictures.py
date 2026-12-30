#!/usr/bin/env python3
"""The last step before an upload: the baked pictures as phones should load them (assets/skins.json).

  python3 tools/blender/pictures.py [--upload DIR] [--only skin,skin] [--smooth]

Furniture: takes build/furniture (tools/blender/furniture/bake.py), puts sets that share a picture into one, moves the UVs of their
meshes, writes <upload>/furniture/<set>.glb and <skin>_<Map>.png, and the same into build/pictures for the renderer (BAKED=build/pictures).
Drops the maps a skin does not list. --smooth: only shrinks roughness and metalness in <upload>/smooth/textures to 512 and removes the
maps that are not listed. Can be run again and again."""
import glob, json, os, shutil, struct, sys
import numpy as np
from PIL import Image
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../..")); args = sys.argv[1:]
def opt(n, d=None):
    return args[args.index(n) + 1] if n in args else d
UP = opt("--upload", "/mnt/project-files/ToyDogfight/upload"); SRC, OUT = f"{ROOT}/build/furniture", f"{ROOT}/build/pictures"; only = (opt("--only") or "").split(",") if opt("--only") else None
SKINS = {k: v for k, v in json.load(open(f"{ROOT}/assets/skins.json")).items() if k != "//"}; MAPS = dict(C="Color", N="Normal", R="Roughness", M="Metalness"); EMPTY = dict(C=128, R=200, M=0)

def smooth():
    folder = f"{UP}/smooth/textures"
    for f in sorted(glob.glob(folder + "/*.png")):
        skin, kind = os.path.basename(f)[:-4].rsplit("_", 1)
        if kind[0] not in SKINS.get(skin, {}).get("maps", "CNRM"): os.remove(f); print("gone", skin, kind); continue
        im = Image.open(f)
        if kind in ("Roughness", "Metalness") and im.width > 512:
            a = np.asarray(im); im = im.resize((64, 64) if a.max() - a.min() <= 2 else (512, 512), Image.BOX); im.save(f, optimize=True); print("smaller", skin, kind, im.size)

def move(path, to, cell, size):
    """the glb with its UVs in the cell of the shared picture (glTF counts them from the top left, like the cell)"""
    b = bytearray(open(path, "rb").read()); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); base = 20 + n + 8; seen = set()
    for m in j["meshes"]:
        for p in m["primitives"]:
            k = p["attributes"].get("TEXCOORD_0")
            if k is None or k in seen: continue
            seen.add(k); a = j["accessors"][k]; v = j["bufferViews"][a["bufferView"]]; assert a["componentType"] == 5126 and "byteStride" not in v
            at = base + v.get("byteOffset", 0) + a.get("byteOffset", 0); uv = np.frombuffer(b, "<f4", a["count"] * 2, at).reshape(-1, 2).copy(); assert uv.min() > -.001 and uv.max() < 1.001, path
            uv = (uv * cell[2:] + cell[:2]) / size; b[at:at + uv.size * 4] = uv.astype("<f4").tobytes()
    open(to, "wb").write(b)

def furniture():
    os.makedirs(OUT, exist_ok=True); up = f"{UP}/furniture"
    for skin, s in SKINS.items():
        cells = s.get("cells") or {skin: [0, 0, *s.get("size", [0, 0])]}
        if "size" not in s or (only and skin not in only): continue
        for c, kind in MAPS.items():
            if c not in s["maps"]:
                for q in {skin, *cells}:
                    for d in (up, OUT):
                        if os.path.exists(f"{d}/{q}_{kind}.png"): os.remove(f"{d}/{q}_{kind}.png")
                continue
            k = 1 if c in "C" + s.get("full", "") else 2; new = None
            for q, (x, y, w, h) in cells.items():
                f = f"{SRC}/{q}_{kind}.png"; im = Image.open(f) if os.path.exists(f) else None
                if im is None: assert c in EMPTY, f; im = Image.new("L", (4, 4), EMPTY[c])
                if new is None: new = Image.new(im.mode if c == "C" else "RGB" if c == "N" else "L", [v // k for v in s["size"]])
                new.paste(im.resize((w // k, h // k), Image.BOX if im.width % (w // k) == 0 and im.height % (h // k) == 0 else Image.LANCZOS).convert(new.mode), (x // k, y // k))
            for q in cells:
                if q != skin and os.path.exists(f"{up}/{q}_{kind}.png"): os.remove(f"{up}/{q}_{kind}.png")
            new.save(f"{up}/{skin}_{kind}.png", optimize=True)
            for q in cells: shutil.copy(f"{up}/{skin}_{kind}.png", f"{OUT}/{q}_{kind}.png")
        W, H = s["size"]
        for q, (x, y, w, h) in cells.items():
            move(f"{SRC}/{q}.glb", f"{up}/{q}.glb", np.array([x, y, w, h], float), np.array([W, H], float)); g = json.load(open(f"{SRC}/{q}.json"))
            for m in g.values(): u = np.array(m["u"]).reshape(-1, 2); u = (np.stack([u[:, 0], 1 - u[:, 1]], 1) * (w, h) + (x, y)) / (W, H); u[:, 1] = 1 - u[:, 1]; m["u"] = u.round(6).ravel().tolist()
            json.dump(g, open(f"{OUT}/{q}.json", "w"), separators=(",", ":"))
        print(skin, s["maps"], s["size"], *cells)
    shutil.copy(f"{SRC}/cloth.json", OUT); shutil.copy(f"{SRC}/cloth.glb", up)  # no pictures

smooth() if "--smooth" in args else furniture()
