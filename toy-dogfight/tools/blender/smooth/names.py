"""load(name): what there is to sculpt. rook.py by itself, the pilots, the planes, and the sets that are drawn from their parts (auto.py)"""
from types import SimpleNamespace
PILOTS, PLANES, SETS = ("maddox", "hatch", "young"), ("sprout", "dart", "bumble", "loop", "comet", "mallard", "saucer"), ("missiles", "pickups", "guards", "rexy", "tide", "motherduck", "keep", "loot", "train", "mission")
def load(name):
    if name == "rook": import rook; return rook
    if name in PILOTS: import pilots as m
    elif name in PLANES: import planes as m
    elif name in SETS: import auto as m
    else: raise SystemExit(f"nothing called {name}")
    return SimpleNamespace(**m.figure(name))
