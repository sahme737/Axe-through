#!/usr/bin/env python3
"""Metal that also looks like metal where nothing is reflected.  python3 tools/blender/metal.py [upload folder]
Weak phones (graphics levels 1 to 12) draw no reflections, and Automatic has none for its first half minute: there a bright metal is
plain white. So the picture itself is as dark as the metal should look, and it mirrors at most 0.6. A Color that was dark enough
already stays as it is. Reads the pictures as they were
made and writes the changed ones into upload/fixes_2; run it again after any of them changed. tools/studio/check_upload.py compares them."""
import os, sys
import numpy as np
from PIL import Image
MOST = .6  # Metalness
JETS, SMOOTH, OLD = ("talon", "manta", "arrow", "grizzly"), ("sprout", "dart", "bumble", "loop", "comet", "mallard", "saucer"), ("workshop",)
FOES = ("rexy", "tide", "keep", "loot", "missiles", "mission")
SOURCE = {**{s: ("textures_v2", "jets_small") for s in JETS}, **{s: ("smooth/textures", "smooth/textures") for s in SMOOTH + FOES}, **{s: ("textures", "textures") for s in OLD}}
DARK = ("sprout", "dart", "bumble", "comet", "mallard", "rexy", "tide", "keep")  # Color changes by less than 0.04: only Metalness
def calm(color, metal):
    """the two pictures of a set, changed; both keep their size and their alpha, which lets the colour of the player through"""
    m = np.asarray(metal.convert("L").resize(color.size, Image.BILINEAR), float)[..., None] / 255; c = np.asarray(color.convert("RGBA"), float); lum = c[..., :3] @ (.3, .59, .11) / 255; lum = lum[..., None]
    k = np.minimum(.6 / (.35 + lum), 1); out = c.copy(); out[..., :3] *= 1 - m * (1 - k); q = np.asarray(metal).astype(float)
    if q.ndim == 2: q = np.minimum(q, MOST * 255)
    else: q[..., :3] = np.minimum(q[..., :3], MOST * 255)
    keep = lambda a, like: Image.fromarray(a.round().astype("uint8"), "RGBA").convert(like.mode) if a.shape[-1] == 4 else Image.fromarray(a.round().astype("uint8")).convert(like.mode)
    return keep(out, color), keep(q, metal)
def pair(up, s): return [Image.open(f"{up}/{d}/{s}_{k}.png") for d, k in zip(SOURCE[s], ("Color", "Metalness"))]
if __name__ == "__main__":
    up = sys.argv[1] if len(sys.argv) > 1 else "/mnt/project-files/ToyDogfight/upload"; os.makedirs(f"{up}/fixes_2", exist_ok=True)
    for s in SOURCE:
        a = pair(up, s); b = calm(*a); m = np.asarray(a[1].convert("L").resize(a[0].size)) > 128; L = [np.asarray(i.convert("L"))[m].mean() / 255 for i in (a[0], b[0])]
        for i, k in zip(b, ("Color", "Metalness")):
            if k == "Metalness" or s not in DARK: i.save(f"{up}/fixes_2/{s}_{k}.png", optimize=True)
        print(f"{s:<9} {a[0].size[0]:>5} {a[1].size[0]:>5}  metal {m.mean() * 100:4.1f}%  brightness {L[0]:.2f} -> {L[1]:.2f}  max {np.asarray(b[1].convert('L')).max() / 255:.2f}")
