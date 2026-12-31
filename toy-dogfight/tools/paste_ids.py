#!/usr/bin/env python3
"""The one way for uploaded asset ids to get into the game. All ids live in assets/ids.json.

  python3 tools/paste_ids.py                    writes the ids into the game
  python3 tools/paste_ids.py --from out.txt     first reads "name = number" lines (what tools/studio/print_ids.luau printed)
  python3 tools/paste_ids.py --slots MODELS.txt first takes new meshes from the art tools (upload/MODELS.txt)
  python3 tools/paste_ids.py --check            changes nothing, says what is still missing; fails if the game is not up to date
  python3 tools/paste_ids.py --root DIR ...     another copy of the project (the test uses it)

Writes: ids in src/shared/Config/Models.luau, Picture in src/shared/Config/Theme.luau, the logo in src/first/Loading.client.luau
(it runs before Theme is there), and one SurfaceAppearance for each set of
textures or flat picture in src/shared/Skins/<name>.model.json (Rojo builds it: a script cannot set these properties).
An empty id makes nothing: the game keeps its version from parts, drawn icons and posters."""
import json, os, re, shutil, sys

args = sys.argv[1:]
def opt(name):
    if name in args: i = args.index(name); args.pop(i); return args.pop(i)
root = opt("--root") or os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
source, slots = opt("--from"), opt("--slots")
check = "--check" in args
if [a for a in args if a != "--check"]: sys.exit(__doc__)
IDS, MODELS, THEME, SKINS, FIRST = (os.path.join(root, p) for p in ("assets/ids.json", "src/shared/Config/Models.luau", "src/shared/Config/Theme.luau", "src/shared/Skins", "src/first/Loading.client.luau"))
MAPS = ("Color", "Normal", "Roughness", "Metalness")
PLAN = {k: v for k, v in json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../assets/skins.json"))).items() if k != "//"}  # which maps, and which sets share a picture
SHARED = {q: skin for skin, s in PLAN.items() for q in s.get("cells", ())}
FLAT = {"workshop_bench_Wood": "workshop_bench", "workshop_wall_Peg": "workshop_wall", "workshop_window_View": "workshop_window",  # one picture on one mesh
        "workshop_plans_PrintA": "workshop_blueprint_talon", "workshop_plans_PrintB": "workshop_blueprint_manta"}
THEMED = ["general"] + ["poster_" + n for n in ("toystorm", "rubberduck", "bigbones", "battle")] + ["icon_" + n for n in ("hangar", "missile", "friends", "battle", "gear", "lock")] + ["logo", "logo_letters", "shaft"]

PLACE = {"workshop_window": "window",  # stands in Theme too: it has to shine by itself, a mesh in a dark room does not
         "logo_letters": "letters"}

def skin_of(key):
    """whose pictures a mesh wears; None: a plain colour (glass, painted wood)"""
    kind, _, slot = key.split("_")
    if key in FLAT: return FLAT[key]
    if kind in ("workshop", "stand"): return "workshop" if slot == "Baked" else None
    return None if kind in ("soft", "rounds") or slot in ("Canopy", "Eye", "Plain") else SHARED.get(kind, kind.replace("Menu", ""))

def read(path): return open(path, encoding="utf-8").read()
out = {}  # path -> new text, None = delete

models = read(MODELS)
if slots:
    text = read(slots)
    lines = re.findall(r"^\t(\w+) = \{ (set = .*?) \},$", text, re.M)
    if not lines: sys.exit(f"No meshes in {slots}")
    old_ids = dict(re.findall(r'^\t(\w+) = "([^"]*)",$', models, re.M))
    for key, _ in lines: models = re.sub(rf"^\t{key} = .*\n", "", models, flags=re.M)
    sets = {k.split("_")[0] for k, _ in lines}
    gone = [k for k in old_ids if k.split("_")[0] in sets and re.search(rf"^\t{k} = ", models, re.M)]
    for key in gone: models = re.sub(rf"^\t{key} = .*\n", "", models, flags=re.M)  # a mesh the artist dropped
    a = models.index("\n}\n", models.index("local Ids:")) + 1
    models = models[:a] + "".join(f'\t{k} = "{old_ids.get(k, "")}",\n' for k, _ in lines) + models[a:]
    a = models.index("\n}\n", models.index("local Meshes:")) + 1
    models = models[:a] + "".join(f"\t{k} = {{ {rest}" + (f', skin = "{skin_of(k)}"' if skin_of(k) else "") + " },\n" for k, rest in lines) + models[a:]
models = re.sub(r'^(\t(\w+) = \{ set = .*skin = ")\w+"', lambda m: f'{m[1]}{skin_of(m[2])}"', models, flags=re.M)  # assets/skins.json may have changed
have = dict(re.findall(r'^\t(\w+) = "([^"]*)",$', models[:models.index("local Meshes:")], re.M))
skins = dict(re.findall(r'^\t(\w+) = \{ set = .*skin = "(\w+)"', models, re.M))
sets_of = sorted({s for k, s in skins.items() if k not in FLAT})

# ids.json has the last word: an id taken out there leaves the game too
ids = json.loads(read(IDS)) if os.path.exists(IDS) else {}
old = {**{k: v for s in ids.get("meshes", {}).values() for k, v in s.items()}}
baked = [k for k in have if k in skins or k.split("_")[0] in {q.split("_")[0] for q in skins}]
mesh = {}
for k in baked: mesh.setdefault(k.split("_")[0], {})[k] = old.pop(k, have[k])
for k, v in old.items():  # any other mesh of Config/Models may stand here too
    if k in have: mesh.setdefault(k.split("_")[0], {})[k] = v
    elif v: sys.exit(f"assets/ids.json: there is no mesh called {k}")
tex = {s: {m: ids.get("textures", {}).get(s, {}).get(m, "") for m in MAPS if m[0] in PLAN.get(s, {}).get("maps", "CNRM")} for s in sets_of}
pics = {p: ids.get("pictures", {}).get(p, "") for p in THEMED + sorted(set(FLAT.values()))}

def clean(v, where):
    v = str(v).strip()
    if not v: return ""
    m = re.fullmatch(r"(?:rbxassetid://|https?://(?:www\.|create\.)?roblox\.com/\D*)?(\d{5,20})(?:[/?].*)?", v)
    if not m: sys.exit(f"{where}: not an asset id: {v}")
    return "rbxassetid://" + m[1]

if source:
    found, strange = 0, []
    for name, num in re.findall(r"([A-Za-z]\w*)(?:\.\w{3})?[\"']?\s*[=:]\s*[\"']?(?:rbxassetid://)?(\d{5,20})\b", read(source)):
        kind, _, last = name.rpartition("_")
        if name in have: mesh.setdefault(name.split("_")[0], {})[name] = num
        elif kind in tex and last in tex[kind]: tex[kind][last] = num
        elif name in pics: pics[name] = num
        else: strange.append(name); continue
        found += 1
    print(f"{found} ids read from {source}" + (f"; not known: {', '.join(strange)}" if strange else ""))

for group, where in ((mesh, "meshes"), (tex, "textures")):
    for s, m in group.items():
        for k in m: m[k] = clean(m[k], f"{where}.{s}.{k}")
for k in pics: pics[k] = clean(pics[k], f"pictures.{k}")
every = [(v, k) for s in mesh.values() for k, v in s.items() if v] + [(v, f"{s}_{k}") for s, m in tex.items() for k, v in m.items() if v] + [(v, k) for k, v in pics.items() if v]
for v in {v for v, _ in every}:
    names = [k for w, k in every if w == v]
    if len({k.replace("Menu_", "_") for k in names}) > 1: sys.exit(  # a jet and its menu twin may share a shape: Roblox then gives one id
        f"The same id {v} stands at {', '.join(names)}")
out[IDS] = json.dumps({"meshes": mesh, "textures": tex, "pictures": pics}, indent=1) + "\n"

# the game's files
for s in mesh.values():
    for k, v in s.items(): models, n = re.subn(rf'^\t{k} = "[^"]*",$', f'\t{k} = "{v}",', models, count=1, flags=re.M)
out[MODELS] = models
theme = read(THEME); a = theme.index("\n\tPicture = {"); b = theme.index("\n\t}", a); block = theme[a:b]
for name in THEMED + list(PLACE):
    box, _, key = PLACE.get(name, name).rpartition("_")
    if box:
        block, n = re.subn(rf'(\b{box} = \{{[^}}]*?\b{key} = )"[^"]*"', lambda m: f'{m[1]}"{pics[name]}"', block, count=1)
    else: block, n = re.subn(rf'(\n\t\t{key} = )"[^"]*"', lambda m: f'{m[1]}"{pics[name]}"', block, count=1)
    if n != 1: sys.exit(f"Config/Theme.luau: no place for {name} in Picture")
out[THEME] = theme[:a] + block + theme[b:]
out[FIRST], n = re.subn(r'^(local LOGO = )"[^"]*"', lambda m: f'{m[1]}"{pics["logo"]}"', read(FIRST), count=1, flags=re.M)
if n != 1: sys.exit("Loading.client.luau: no place for the logo")
want = {s: {f"{m}Map": v for m, v in maps.items() if v} for s, maps in tex.items() if maps["Color"]}
want |= {p: {"ColorMap": pics[p]} for p in FLAT.values() if pics[p]}
for name, maps in want.items():
    out[f"{SKINS}/{name}.model.json"] = json.dumps({"className": "SurfaceAppearance", "properties": {"AlphaMode": "Overlay", **maps}}, indent=1) + "\n"
for f in os.listdir(SKINS) if os.path.isdir(SKINS) else []:
    if f.endswith(".model.json") and f"{SKINS}/{f}" not in out: out[f"{SKINS}/{f}"] = None

changed = [p for p, text in out.items() if (read(p) if os.path.exists(p) else None) != text]
if not check:
    for p in changed:
        if out[p] is None: os.remove(p)
        else: os.makedirs(os.path.dirname(p), exist_ok=True); open(p, "w", encoding="utf-8").write(out[p])
    if os.path.isdir(SKINS) and not os.listdir(SKINS): os.rmdir(SKINS)
print(("Not written yet: " if check else "Written: ") + (", ".join(os.path.relpath(p, root) for p in changed) or "nothing, all up to date"))
# what is still missing
for s, m in mesh.items():
    n = sum(1 for v in m.values() if v); skin = next((skins[k] for k in m if k in skins and k not in FLAT), None)
    note = "" if not n else "in the game" if n == len(m) else "missing: " + ", ".join(k for k in m if not m[k])
    if n and skin and not tex[skin]["Color"]: note += f"; waits for the Color picture of {skin}"
    print(f"  meshes {s}: {n} of {len(m)}  {note}")
for s, m in tex.items():
    n = [k for k in m if m[k]]; print(f"  textures {s}: {len(n)} of {len(m)}" + ("  missing: " + ", ".join(k for k in m if not m[k]) if 0 < len(n) < len(m) else ""))
print(f"  pictures: {sum(1 for v in pics.values() if v)} of {len(pics)}")
if check and changed: sys.exit(1)
