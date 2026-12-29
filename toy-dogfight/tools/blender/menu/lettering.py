"""Puts the lettering of the baked jets right in the finished Color pictures, without a new bake: the unwrap and the meshes stay.
The bake projects the drawing from above through the whole wing, so writing came out mirrored underneath, and the big numbers on the
wings stood on their heads for whoever flies behind. Here: nothing written underneath; wing numbers read from behind.
  bash tools/blender/menu/run.sh lettering.py [talon manta arrow grizzly]     UPLOAD/textures/*_Color.png -> UPLOAD/textures_v2/"""
import os, sys
import cv2
import numpy as np
from PIL import Image
from scipy import ndimage
import textures as T
import warbirds as W
UP = os.environ.get("UPLOAD", "/mnt/project-files/ToyDogfight/upload"); FREE = ("Paint", "Team", "Stealth")
# text, place, size, font, turn as in textures.py and warbirds.py; the last: None, or where a wing number goes on top, turned round
RAJ, SAI = "Rajdhani-Bold.ttf", "SairaStencil.ttf"
TEXT = {"talon": [("07", (5.75, 2.36), .52, SAI, 270, (6.45, 2.64)), ("NO STEP", (6.45, -1.62), .09, RAJ, 90, None), ("NO STEP", (6.45, 1.62), .09, RAJ, 90, None)],
        "manta": [("MANTA 02", (3.6, 2.45), .13, SAI, 90, None), ("NO STEP", (3.6, -2.45), .13, SAI, 90, None)],
        "arrow": [("NO STEP", (2.9, 1.2), .10, RAJ, 90, None), ("NO STEP", (2.9, -1.2), .10, RAJ, 90, None), ("04", (3.55, 3.85), .42, SAI, 270, (3.55, 3.85))],
        "grizzly": [("NO STEP", (.9, 1.2), .13, RAJ, 90, None), ("NO STEP", (.9, -1.2), .13, RAJ, 90, None), ("08", (.1, 2.70), .62, SAI, 270, (.1, 2.70))]}
# studs of the mesh -> units of the drawing (along the hull, across)
BACK = {"talon": lambda x, z: (z / 1.03 + 5.62, x / 1.23), "manta": lambda x, z: (z / 1.13 + 2.6, x / 1.025)}

def sheet(kind):
    T.YM = 6.2 if kind == "manta" else 3.6
    s = W.Sheet(kind, True) if kind in W.OFF else T.Sheet(T.S1 - T.S0, 2 * T.YM, True)
    s.col.paste((0, 0, 0), (0, 0, s.w, s.h)); return s

def where(path, size):
    """for every texel: the point of the hull it paints and which way that looks"""
    v, vt, vn, tri, cur = [], [], [], [], None
    for l in open(path):
        q = l.split()
        if not q: continue
        if q[0] == "o": cur = q[1].split("_")[2]
        elif q[0] == "v": v.append([float(x) for x in q[1:4]])
        elif q[0] == "vt": vt.append([float(x) for x in q[1:3]])
        elif q[0] == "vn": vn.append([float(x) for x in q[1:4]])
        elif q[0] == "f" and cur in FREE: tri.append([[int(x) - 1 for x in c.split("/")] for c in q[1:4]])
    v, vt, vn = map(np.array, (v, vt, vn)); out = np.full((size, size, 4), np.nan, np.float32)
    for t in tri:
        p = np.array([vt[c[1]] for c in t]) * (size, -size) + (0, size); a = np.array([[*v[c[0]], vn[c[2]][1]] for c in t])
        x0, y0 = np.floor(p.min(0)).astype(int); x1, y1 = np.ceil(p.max(0)).astype(int) + 1; x, y = np.meshgrid(np.arange(x0, x1) + .5, np.arange(y0, y1) + .5)
        M = np.array([[p[1, 0] - p[0, 0], p[2, 0] - p[0, 0]], [p[1, 1] - p[0, 1], p[2, 1] - p[0, 1]]])
        if abs(np.linalg.det(M)) < 1e-9: continue
        b = np.einsum("ij,jkl->ikl", np.linalg.inv(M), np.stack([x - p[0, 0], y - p[0, 1]])); inside = (b[0] > -.02) & (b[1] > -.02) & (b.sum(0) < 1.02) & (x > 0) & (y > 0) & (x < size) & (y < size)
        val = a[0] + b[0][..., None] * (a[1] - a[0]) + b[1][..., None] * (a[2] - a[0]); iy, ix = y[inside].astype(int), x[inside].astype(int); out[iy, ix] = val[inside]
    hole = np.isnan(out[..., 0]); d, near = ndimage.distance_transform_edt(hole, return_indices=True); grown = out[near[0], near[1]]; grown[d > 14] = np.nan      # the coloured margin round every island too
    return grown

def main(kind):
    pic = np.asarray(Image.open(f"{UP}/textures/{kind}_Color.png")).astype(np.float32) / 255; size = pic.shape[0]; at = where(f"{UP}/meshes/{kind}Menu.obj", size); ok = ~np.isnan(at[..., 0])
    a, b = BACK.get(kind, lambda x, z: (z, x))(np.nan_to_num(at[..., 0]), np.nan_to_num(at[..., 2])); up = np.nan_to_num(at[..., 3]) > 0
    def look(s): X, Y = s.p(a, b); return ndimage.map_coordinates(np.asarray(s.col)[..., 0].astype(np.float32) / 255, [Y, X], order=1, mode="constant") * ok
    old, turn, new = sheet(kind), sheet(kind), sheet(kind)
    for t, p, size_, font, rot, big in TEXT[kind]:
        old.text(t, p, size_, (255,) * 3, font, rot)
        if big: turn.text(t, p, size_, (255,) * 3, font, rot); new.text(t, big, size_, (255,) * 3, font, rot - 180)
    gone = (look(old) > .02) & ~up | (look(turn) > .02) & up
    gone = cv2.dilate(gone.astype(np.uint8), np.ones((7, 7), np.uint8))
    # over the hull's colour: light and dark of the picture and how much of it, filled in from what lies around the letters
    prem = np.dstack([pic[..., 0] * pic[..., 3], pic[..., 3]]); fill = np.dstack([cv2.inpaint((prem[..., i] * 255).astype(np.uint8), gone, 5, cv2.INPAINT_TELEA) for i in range(2)]).astype(np.float32) / 255
    out = pic.copy(); g = gone > 0; al = fill[..., 1]; out[g] = np.dstack([np.clip(fill[..., 0] / np.maximum(al, .02), 0, 1)] * 3 + [al])[g]
    ink = look(new) * up; dark = out[..., 3] * (out[..., 0] < .3); noise = ndimage.gaussian_filter(np.random.default_rng(7).random((size, size)), 2.2); noise = (noise - noise.min()) / np.ptp(noise)
    ink *= np.clip(1 - dark * 1.2, 0, 1) * np.where(noise > .70, .45, .95); A = ink + out[..., 3] * (1 - ink); rgb = (np.array([.894, .886, .847]) * ink[..., None] + out[..., :3] * (out[..., 3] * (1 - ink))[..., None]) / np.maximum(A, 1e-4)[..., None]
    out = np.where((ink > .01)[..., None], np.dstack([rgb, A]), out)
    os.makedirs(UP + "/textures_v2", exist_ok=True); Image.fromarray((out.clip(0, 1) * 255 + .5).astype(np.uint8), "RGBA").save(f"{UP}/textures_v2/{kind}_Color.png", optimize=True); print(kind, int(g.sum()), "texels cleaned", int((ink > .3).sum()), "written", flush=True)
if __name__ == "__main__":
    for k in sys.argv[1:] or TEXT: main(k)
