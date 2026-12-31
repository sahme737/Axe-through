"""Shows what MeshKit will show once the uploads exist: hero meshes where a piece has them, parts for the rest.
python3 merge.py parts.json hero.json out.json"""
import json, sys
jobs, hero = json.load(open(sys.argv[1])), json.load(open(sys.argv[2]))
KEEP = ("Glass", "DecalA", "DecalB", "PropA", "PropB")
FIX = {"Paint": 0, "Trim": 0, "Team": 0, "Stripe": 0}
for job in jobs:
    kind = job["job"].split(":")[1] if ":" in job["job"] else job["job"]
    sets = {"train": ["engine", "coach"]}.get(kind, [kind])
    team = job["job"].split(":")[2] if kind != "train" else "1"
    look = {"Steel": {"color": [.77, .8, .84], "material": "SmoothPlastic", "reflect": .22, "clear": 0}, "Brass": {"color": [1, .77, .29], "material": "SmoothPlastic", "reflect": .22, "clear": 0}}
    for p in job["parts"]: look.setdefault(p["slot"], p)
    look["StripeMid"] = look["Stripe" if team == "1" else "Team"] if kind != "train" else None
    out = []
    pieces = {m["piece"] for s in sets for m in hero[s]}
    for p in job["parts"]:
        if p["piece"] not in pieces or p["slot"] in KEEP: out.append(p)
    shifts = [0]
    for s in sets:
        for dz in ([13.3, 26.7] if s == "coach" else [0]):
            for m in hero[s]:
                c = look.get(m["slot"]) or look.get({"Hub": "Team", "Scarf": "Team", "Wood": "Brass"}.get(m["slot"], ""))
                if not c: print("no colour for", m["slot"]); c = {"color": [1, 0, 1], "material": "SmoothPlastic", "reflect": 0, "clear": 0}
                out.append({"shape": "Mesh", "verts": [[v[0], v[1], v[2] + dz] for v in m["verts"]], "faces": m["faces"], "color": c["color"], "material": c["material"], "reflect": c["reflect"], "clear": c["clear"]})
    job["parts"] = out
json.dump(jobs, open(sys.argv[3], "w"))
