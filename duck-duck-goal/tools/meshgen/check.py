"""Check every OBJ in assets/meshes (or a given folder). Smooth-shaded version.

    python tools/meshgen/check.py [mesh_dir]

For each piece: every connected part is closed and consistently wound (each
edge used exactly twice, once in each direction), has positive volume
(outward-facing), and no face has (near) zero area. Also checks that each
vertex normal of every face corner points to the face's outside (smooth
normals may lean, but never flip), and that every piece is under 10k tris. Exits 1 on any failure.
"""
from __future__ import annotations

import json
import os
import sys
from collections import defaultdict

import numpy as np

AREA_EPS = 1e-7


def load(path):
    v, vn, faces = [], [], []
    with open(path) as fh:
        for ln in fh:
            if ln.startswith("v "):
                v.append([float(x) for x in ln.split()[1:4]])
            elif ln.startswith("vn "):
                vn.append([float(x) for x in ln.split()[1:4]])
            elif ln.startswith("f "):
                toks = ln.split()[1:]
                idx = [int(t.split("/")[0]) - 1 for t in toks]
                ni = [int(t.split("/")[-1]) - 1 for t in toks]
                faces.append((idx, ni))
    return np.array(v), np.array(vn), faces


def check(path):
    v, vn, faces = load(path)
    errs = []
    tris = [f for f, _ in faces]
    if any(len(f) != 3 for f in tris):
        errs.append("non-triangle face")
    directed = defaultdict(int)
    for a, b, c in tris:
        for e in ((a, b), (b, c), (c, a)):
            directed[e] += 1
    bad_edges = 0
    for (a, b), n in directed.items():
        if n != 1 or directed.get((b, a), 0) != 1:
            bad_edges += 1
    if bad_edges:
        errs.append(f"{bad_edges} open/non-manifold/flipped edges")
    degenerate = 0
    normal_mismatch = 0
    for (a, b, c), ni in faces:
        n = np.cross(v[b] - v[a], v[c] - v[a])
        area = np.linalg.norm(n) / 2
        if area < AREA_EPS:
            degenerate += 1
        elif min(np.dot(n / (2 * area), vn[k]) for k in ni) < 0.05:
            normal_mismatch += 1
    if degenerate:
        errs.append(f"{degenerate} degenerate faces")
    if normal_mismatch:
        errs.append(f"{normal_mismatch} normals disagree with winding")
    # connected parts by shared vertex index
    parent = list(range(len(v)))

    def find(x):
        while parent[x] != x:
            parent[x] = parent[parent[x]]
            x = parent[x]
        return x

    for a, b, c in tris:
        for x, y in ((a, b), (b, c)):
            rx, ry = find(x), find(y)
            if rx != ry:
                parent[rx] = ry
    vol = defaultdict(float)
    for a, b, c in tris:
        vol[find(a)] += np.dot(v[a], np.cross(v[b], v[c])) / 6
    inward = sum(1 for x in vol.values() if x <= 0)
    if inward:
        errs.append(f"{inward} of {len(vol)} parts inward-facing or flat")
    if len(tris) > 10000:
        errs.append("over 10k triangles")
    return len(tris), len(vol), errs


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("-")]
    d = args[0] if args else os.path.join(os.path.dirname(__file__), "..", "..", "assets", "meshes")
    d = os.path.abspath(d)
    manifest = json.load(open(os.path.join(d, "manifest.json")))
    failed = 0
    groups = defaultdict(int)
    for m in manifest:
        tris, parts, errs = check(os.path.join(d, m["file"]))
        groups[m["group"]] += tris
        status = "ok" if not errs else "FAIL " + "; ".join(errs)
        if errs or "-v" in sys.argv:
            print(f"{m['name']:20s} {tris:5d} tris {parts:3d} parts  {status}")
        failed += bool(errs)
    for g, t in groups.items():
        print(f"  {g:12s} {t:6d}")
    print(f"{len(manifest)} pieces, {sum(groups.values())} triangles, {failed} failed")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
