"""Puts the finished files into the upload folder and writes LIST.md, MODELS.txt (lines for Config/Models.luau) and list.json.
  python3 pack.py       takes from $OUT whatever is ready; run it again when more is ready"""
from common import *
import json, shutil
from PIL import Image
SRC, DST = os.environ["OUT"], os.environ.get("DST", "/mnt/project-files/ToyDogfight/upload")
NAME = dict(talon="Talon-7", manta="Night Manta", arrow="Dark Arrow", grizzly="Grizzly", workshop="things of the workshop", stand="plane stand"); READY = os.environ.get("READY", "talon manta workshop").split()
for d in ("meshes", "textures", "pictures"): os.makedirs(f"{DST}/{d}", exist_ok=True)
def put(kind, f): shutil.copy(f"{SRC}/{kind}/{f}", f"{DST}/{kind}/{f}"); return f"{kind}/{f}"
kb = lambda p: f"{os.path.getsize(DST + '/' + p) / 1024:,.0f} KB"
px = lambda p: "x".join(map(str, Image.open(DST + "/" + p).size))
rows, sets, all_ = [], [], {}
def picture(f, what, slot):
    im = Image.open(f"{SRC}/pictures/{f}"); im.convert("RGBA" if im.mode == "RGBA" else "RGB").save(f"{SRC}/pictures/{f}", optimize=True)
    p = put("pictures", f); rows.append((p, what, f"{px(p)}, {kb(p)}", slot)); all_[p] = dict(what=what, slot=slot)
sheet_ = Image.open(f"{SRC}/pictures/icons_sheet.png")
for i, n in enumerate(("hangar", "missile", "friends", "battle", "coin", "star", "gear", "lock")): sheet_.crop((i % 4 * 256, i // 4 * 256, i % 4 * 256 + 256, i // 4 * 256 + 256)).save(f"{SRC}/pictures/icon_{n}.png", optimize=True)
tex = []
for p in READY:
    for w in ("Color", "Normal", "Roughness", "Metalness"): f = put("textures", f"{p}_{w}.png"); tex.append((f, f"{NAME[p]}: {w}", f"{px(f)}, {kb(f)}", f"SurfaceAppearance.{w}Map of every `{p}_...`" + (f" and `{p}Menu_...`" if p != "workshop" else " `_Baked` mesh and `stand_stand_Baked`")))
    info = json.load(open(work(p + ".json")))
    for k, d in (info.items() if p == "workshop" else ((p, info["fly"]), (p + "Menu", info["menu"]))): sets.append((put("meshes", k + ".obj"), k, d))
picture("poster_toystorm.png", "Poster Toy Raid: fort, searchlights, General Crumbs with his biscuit badge", "Theme.Picture.poster.toystorm"); picture("poster_rubberduck.png", "Poster Rubber Duck: galleon in the bath", "Theme.Picture.poster.rubberduck"); picture("poster_bigbones.png", "Poster Big Bones: Rexy before the moon", "Theme.Picture.poster.bigbones"); picture("poster_battle.png", "Poster Battle 6 v 6: two squads between the two forts, evening in the house", "Theme.Picture.poster.battle"); picture("general.png", "Portrait of General Crumbs", "Theme.Picture.general")
for n in ("hangar", "missile", "friends", "battle", "gear", "lock"): picture(f"icon_{n}.png", f"Icon {n}, white on clear", f"Theme.Picture.icon.{n}")
picture("icon_star.png", "Icon star, white on clear", "none yet (UI draws its own)"); picture("icon_coin.png", "Coin with a plane", "none yet (UI draws its own)")
if "workshop" in READY:
    for f, w, s in (("workshop_bench", "Bench top", "workshop_bench_Wood"), ("workshop_wall", "Peg wall", "workshop_wall_Peg"), ("workshop_window", "Night in the window", "workshop_window_View"), ("workshop_blueprint_talon", "Plan of the Talon-7", "workshop_plans_PrintA"), ("workshop_blueprint_manta", "Plan of the Night Manta", "workshop_plans_PrintB")): picture(f + ".png", w, f"ColorMap (or TextureID) of mesh `{s}`")
    shutil.copy(SRC + "/workshop.json", DST + "/workshop.json")
v = lambda q: "v3(" + ", ".join(f"{x:g}" for x in q) + ")"; ids, me = [], []
for f, k, d in sets:
    for key, q in d.items():
        s, piece, slot = key.split("_"); size = [max(x, .05) for x in q["size"]]; spin = ', spin = v3(0, -0.12, -4.05), axis = v3(0, 0, 1)' if slot == "Gun" else ""
        ids.append(f'\t{key} = "",'); me.append(f'\t{key} = {{ set = "{s}", piece = "{piece}", slot = "{slot}", size = {v(size)}, center = {v(q["center"])}{spin} }},'); all_[key] = dict(file=f, tris=q["tris"], size=size, center=q["center"])
open(DST + "/MODELS.txt", "w").write("-- Lines for src/shared/Config/Models.luau (tools/paste_ids.py --slots puts them there)\n-- into Ids\n" + "\n".join(ids) + "\n\n-- into Meshes\n" + "\n".join(me) + "\n"); json.dump(all_, open(DST + "/list.json", "w"), indent=1)
T = lambda h, R: "| " + " | ".join(h) + " |\n|" + "---|" * len(h) + "\n" + "\n".join("| " + " | ".join(str(c) for c in r) + " |" for r in R) + "\n"
o = "# Files for upload\n\nMade by `tools/blender/menu` (export.py, warbirds.py, workshop.py, sheet.py, general.py, pack.py). Nothing here has been uploaded or seen in Studio. All designs are our own; no real numbers, no lettering on the posters (only the small 07 on the jet's tail).\n\n"
o += open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../studio/STEPS.md")).read() + "\n"  # the work on the PC
o += "## Order of upload\n\n1. **Posters, portrait, icons** (`pictures/poster_*`, `general`, `icon_*`): they work alone.\n2. **Textures** (`textures/*`): 4 per plane, 4 for the workshop. Needed before the meshes look right.\n3. **Talon-7 and Night Manta**, first `talon.obj`, `manta.obj` (flight), then `talonMenu.obj`, `mantaMenu.obj`.\n4. **Workshop**: `workshop.obj`, `stand.obj`, `pictures/workshop_*`.\n" + ("5. **" + " and ".join(NAME[p] for p in READY if p in ("arrow", "grizzly")) + "**.\n" if any(p in READY for p in ("arrow", "grizzly")) else "")
o += "\nEach `.obj` holds several objects; the object's name is the key in `Config/Models`. Import with -Z forward, +Y up, 1 unit = 1 stud, **do not** merge, and upload one MeshPart per object. `workshop.obj` is in bench units: HangarSet scales the set by 1.1. A piece switches over only when all its keys have loaded, so upload whole sets.\n\n"
o += "## Pictures\n\n" + T(("File", "What", "Size", "Slot"), rows) + "\n## Textures\n\n" + T(("File", "What", "Size", "Where"), tex)
o += "\n## Meshes\n\nLimit is 20,000 triangles per mesh; ours for flight is 6,000 per plane. Sizes in studs (workshop: bench units). `MODELS.txt` has the finished lines with size and centre.\n\n" + T(("File", "Set", "Objects", "Triangles", "File size"), [(f, k, len(d), f"{sum(q['tris'] for q in d.values()):,}", kb(f)) for f, k, d in sets])
for f, k, d in sets: o += f"\n### {k}\n\n" + T(("Key in Config/Models", "Triangles", "Size", "Centre"), [(f"`{a}`", f"{q['tris']:,}", " x ".join(f"{x:g}" for x in q["size"]), ", ".join(f"{x:g}" for x in q["center"])) for a, q in d.items()])
if "workshop" in READY: o += "\n## The scene\n\n`workshop.json`: camera, lights, both planes, mood and the place of every copy in studs. Light brightness is a guess.\n"
open(DST + "/LIST.md", "w").write(o); print(len(rows), "pictures", len(tex), "textures", len(ids), "meshes", READY)
