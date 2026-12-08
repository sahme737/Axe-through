"""Axe Through mesh set, modelled after the trailer (docs/VIDEO_BREAKDOWN.md).

Each model is split into single-colour pieces; the game colours each piece
with MeshPart.Color, so axe tiers and zone themes can recolour the same mesh.
Run gen.py to write assets/meshes/*.obj and assets/meshes/manifest.json.
"""
from __future__ import annotations

import math
import random

import numpy as np

from geom import Mesh, blob, bevel_box, cone, cylinder, dome, hull, leaf, loft, slab

TAU = math.tau


def rng_for(name: str) -> random.Random:
    return random.Random(sum(ord(c) * (i + 1) for i, c in enumerate(name)))


# ---------------------------------------------------------------------------
# Axe: double-bit, crescent blades with horn tips, white edge band, banded
# dark handle. Handle along +Y from 0; blades spread along X; thin in Z.
# ---------------------------------------------------------------------------
AXE_TOP = 5.4  # blade centre height


def _blade(side: int, r_neck: float = 0.5, reach: float = 2.5, half_h: float = 2.2, thick_in: float = 0.2,
           thick_out: float = 0.05, u0: float = 0.0, u1: float = 1.0) -> Mesh:
    """Flared axe bit: narrow neck at the socket, wide convex cutting edge with
    horn tips that sweep up and down (the trailer's double-bit silhouette)."""
    x_neck = 0.36

    def fn(u, t):
        u = u0 + (u1 - u0) * u
        v = (t - 0.5) * 2  # -1..1 along the edge
        # neck half-height grows into the full edge height with a concave flare
        hh = r_neck + (half_h - r_neck) * (u ** 1.7)
        x = x_neck + reach * u
        # convex cutting edge: bulge outward in the middle, horns pulled back
        x += 0.45 * (u ** 3) * (1 - v * v)
        y = AXE_TOP + v * hh
        return (side * x, y)

    def th(u):
        u = u0 + (u1 - u0) * u
        return thick_in + (thick_out - thick_in) * u

    return slab(fn, 10, 12, th)


def axe() -> dict:
    blade = Mesh()
    edge = Mesh()
    for side in (1, -1):
        blade.add(_blade(side, u1=0.9))
        edge.add(_blade(side, u0=0.88, thick_in=0.2, thick_out=0.04))
    handle = cylinder(8, 0.2, 0.17, AXE_TOP + 0.9, y0=0.15)
    metal = Mesh()
    metal.add(bevel_box(0.75, 2.2, 0.55, 0.12).translate(0, AXE_TOP, 0))  # socket
    metal.add(cone(6, 0.26, 0.7, y0=AXE_TOP + 1.05))  # top spike
    metal.add(cylinder(8, 0.3, 0.3, 0.32, y0=0.0))  # pommel
    metal.add(cylinder(8, 0.25, 0.25, 0.22, y0=1.2))  # grip bands
    metal.add(cylinder(8, 0.24, 0.24, 0.22, y0=AXE_TOP - 1.65))
    return {"AxeBlade": blade, "AxeEdge": edge, "AxeHandle": handle, "AxeMetal": metal}


# ---------------------------------------------------------------------------
# Zone plants. Origin at ground centre; roughly 3-4.5 studs tall.
# ---------------------------------------------------------------------------
def _spikes_on(body_centres, count, length, radius, rng, ymin=0.6) -> Mesh:
    out = Mesh()
    for _ in range(count):
        cx, cy, cz, r = body_centres[rng.randrange(len(body_centres))]
        a = rng.uniform(0, TAU)
        e = rng.uniform(-0.15, 0.9)
        d = np.array([math.cos(a) * math.cos(e), math.sin(e), math.sin(a) * math.cos(e)])
        base = np.array([cx, cy, cz]) + d * r * 0.8
        if base[1] < ymin:
            continue
        s = cone(5, radius, length)
        # rotate +Y to d
        y = np.array([0, 1.0, 0])
        axis = np.cross(y, d)
        ang = math.acos(max(-1, min(1, float(np.dot(y, d)))))
        if np.linalg.norm(axis) > 1e-6:
            axis /= np.linalg.norm(axis)
            K = np.array([[0, -axis[2], axis[1]], [axis[2], 0, -axis[0]], [-axis[1], axis[0], 0]])
            R = np.eye(3) + math.sin(ang) * K + (1 - math.cos(ang)) * K @ K
            M = np.eye(4)
            M[:3, :3] = R
            s.apply(M)
        s.translate(*base)
        out.add(s)
    return out


def thorn_bush() -> dict:
    rng = rng_for("thorn")
    body = Mesh()
    centres = [(0, 1.3, 0, 1.45), (0.9, 1.0, 0.3, 1.0), (-0.8, 1.05, -0.4, 1.05), (0.2, 2.15, -0.1, 0.95)]
    for cx, cy, cz, r in centres:
        body.add(blob(r, r * 0.9, r, 26, rng, 0.14).translate(cx, cy, cz))
    spikes = _spikes_on(centres, 18, 1.15, 0.3, rng)
    return {"ThornBody": body, "ThornSpikes": spikes}


def blossom_tree() -> dict:
    rng = rng_for("blossom")
    trunk = cylinder(6, 0.28, 0.18, 2.6)
    trunk.add(cylinder(5, 0.12, 0.06, 0.9).rotate(rz=0.7).translate(0.1, 1.7, 0))
    canopy = Mesh()
    for cx, cy, cz, r in [(0, 3.0, 0, 1.25), (0.5, 3.6, 0.2, 0.95), (-0.45, 3.5, -0.3, 0.95), (0, 4.25, 0, 0.85)]:
        canopy.add(blob(r, r * 0.95, r, 22, rng, 0.15).translate(cx, cy, cz))
    return {"BlossomTrunk": trunk, "BlossomCanopy": canopy}


def wheat_fan() -> dict:
    rng = rng_for("wheat")
    leaves = Mesh()
    n = 16
    for i in range(n):
        a = i / n * TAU + rng.uniform(-0.2, 0.2)
        inner = i % 3 == 0
        length = rng.uniform(2.8, 3.6) if not inner else rng.uniform(3.6, 4.3)
        lf = leaf(length, rng.uniform(1.3, 1.6), 0.26, rng.uniform(0.6, 1.1) if not inner else 0.4)
        lf.rotate(rx=-(rng.uniform(0.55, 0.95) if not inner else rng.uniform(0.1, 0.3))).rotate(ry=a)
        leaves.add(lf)
    base = cylinder(7, 0.55, 0.35, 0.5)
    return {"WheatLeaves": leaves, "WheatBase": base}


def cactus() -> dict:
    rng = rng_for("cactus")
    body = Mesh()
    body.add(cylinder(8, 0.75, 0.65, 3.2))
    body.add(dome(0.65, 0.45, 8, 1, rng, 0.02).translate(0, 3.2, 0))
    for side, h, length in ((1, 1.4, 1.3), (-1, 1.9, 1.1)):
        arm = cylinder(7, 0.36, 0.32, 0.9).rotate(rz=-side * math.pi / 2).translate(side * 0.55, h, 0)
        up = cylinder(7, 0.34, 0.3, length).translate(side * 1.35, h - 0.1, 0)
        cap = dome(0.3, 0.22, 7, 1, rng, 0.02).translate(side * 1.35, h - 0.1 + length, 0)
        body.add(arm).add(up).add(cap)
    flowers = Mesh()
    for a in (0.3, 2.4, 4.4):
        flowers.add(blob(0.24, 0.18, 0.24, 12, rng).translate(math.cos(a) * 0.35, 3.62, math.sin(a) * 0.35))
    return {"CactusBody": body, "CactusFlowers": flowers}


def onion() -> dict:
    rng = rng_for("onion")
    pts = []
    for i in range(10):
        a = i / 10 * TAU
        for y, r in ((0.05, 0.7), (0.6, 1.25), (1.3, 1.15), (1.9, 0.55)):
            k = 1 + rng.uniform(-0.05, 0.05)
            pts.append([math.cos(a) * r * k, y, math.sin(a) * r * k])
    pts.append([0, 2.55, 0])
    body = hull(pts)
    leaves = Mesh()
    for i in range(4):
        lf = leaf(rng.uniform(1.6, 2.2), 0.35, 0.14, rng.uniform(0.2, 0.6)).rotate(ry=i * TAU / 4 + 0.4).translate(0, 2.3, 0)
        leaves.add(lf)
    return {"OnionBody": body, "OnionLeaves": leaves}


def reeds() -> dict:
    rng = rng_for("reeds")
    blades = Mesh()
    for i in range(10):
        a = rng.uniform(0, TAU)
        r = rng.uniform(0.1, 0.6)
        lf = leaf(rng.uniform(3.6, 5.0), rng.uniform(0.3, 0.45), 0.14, rng.uniform(0.3, 1.0))
        lf.rotate(ry=rng.uniform(0, TAU)).translate(math.cos(a) * r, 0, math.sin(a) * r)
        blades.add(lf)
    heads = Mesh()
    for i in range(3):
        a = i * 2.1
        heads.add(cylinder(6, 0.16, 0.14, 0.9, y0=3.6 + i * 0.25).translate(math.cos(a) * 0.3, 0, math.sin(a) * 0.3))
    return {"ReedBlades": blades, "ReedHeads": heads}


def crystal() -> dict:
    rng = rng_for("crystal")
    body = Mesh()
    tips = Mesh()
    for i, (x, z, h, r, tilt) in enumerate([(0, 0, 3.6, 0.55, 0.05), (0.7, 0.3, 2.4, 0.4, -0.4), (-0.65, -0.2, 2.6, 0.42, 0.4),
                                             (0.2, -0.7, 1.8, 0.35, 0.35), (-0.3, 0.7, 1.6, 0.32, -0.3)]):
        pts = []
        for k in range(6):
            a = k / 6 * TAU
            pts.append([math.cos(a) * r, 0, math.sin(a) * r])
            pts.append([math.cos(a) * r * 0.92, h * 0.78, math.sin(a) * r * 0.92])
        shaft = hull(pts)
        tip = cone(6, r * 0.92, h * 0.28, y0=h * 0.78)
        ang = rng.uniform(0, TAU)
        for m in (shaft, tip):
            m.rotate(rz=tilt).rotate(ry=ang).translate(x, 0, z)
        body.add(shaft)
        tips.add(tip)
    return {"CrystalBody": body, "CrystalTips": tips}


def spike_pod() -> dict:
    rng = rng_for("pod")
    stalk = Mesh()
    bands = Mesh()
    for i in range(5):
        y = i * 0.42
        (stalk if i % 2 == 0 else bands).add(cylinder(7, 0.22 - i * 0.01, 0.2 - i * 0.01, 0.42, y0=y))
    pod_c = (0, 2.75, 0, 1.05)
    body = blob(1.05, 0.95, 1.05, 30, rng, 0.08).translate(0, 2.75, 0)
    spikes = _spikes_on([pod_c], 9, 0.95, 0.26, rng, ymin=2.2)
    spots = Mesh()
    for a in (0.4, 2.0, 3.7, 5.2):
        spots.add(blob(0.2, 0.2, 0.08, 10, rng).rotate(ry=-a + math.pi / 2).translate(math.cos(a) * 1.0, 2.6, math.sin(a) * 1.0))
    return {"PodStalk": stalk, "PodBands": bands, "PodBody": body, "PodSpikes": spikes, "PodSpots": spots}


def shroom() -> dict:
    rng = rng_for("shroom")
    stem = cylinder(8, 0.55, 0.42, 1.9)
    cap = dome(1.7, 1.25, 10, 2, rng, 0.05).translate(0, 1.75, 0)
    cap.add(cylinder(10, 1.7, 1.55, 0.25, y0=1.55))
    spots = Mesh()
    for i in range(6):
        a = i / 6 * TAU + rng.uniform(-0.3, 0.3)
        e = rng.uniform(0.35, 1.0)
        x, y, z = math.cos(a) * math.cos(e) * 1.65, 1.75 + math.sin(e) * 1.2, math.sin(a) * math.cos(e) * 1.65
        spots.add(blob(0.3, 0.3, 0.3, 10, rng).scale(1, 0.45, 1).translate(x, y, z))
    return {"ShroomStem": stem, "ShroomCap": cap, "ShroomSpots": spots}


def coral() -> dict:
    rng = rng_for("coral")
    branches = Mesh()
    tips = Mesh()
    branches.add(cylinder(7, 0.6, 0.5, 0.7))
    for i in range(6):
        a = i / 6 * TAU + rng.uniform(-0.2, 0.2)
        tilt = rng.uniform(0.25, 0.6)
        length = rng.uniform(2.2, 3.4)
        b = cylinder(6, 0.26, 0.18, length).rotate(rz=tilt).rotate(ry=a).translate(0, 0.5, 0)
        branches.add(b)
        tip = np.array([-math.sin(tilt) * length, 0.5 + math.cos(tilt) * length, 0.0])
        c, s = math.cos(a), math.sin(a)
        tip = [tip[0] * c, tip[1], -tip[0] * s]
        tips.add(blob(0.36, 0.36, 0.36, 12, rng).translate(*tip))
    return {"CoralBranches": branches, "CoralTips": tips}


# ---------------------------------------------------------------------------
# Scenery
# ---------------------------------------------------------------------------
def tree_tiered() -> dict:
    """Trailer hub tree: tall trunk, canopy of stacked faceted dome tiers."""
    rng = rng_for("tree_tiered")
    trunk = cylinder(7, 0.55, 0.38, 5.0)
    canopy = Mesh()
    for y, r, h in ((3.8, 3.1, 2.3), (5.3, 2.6, 2.1), (6.7, 1.9, 1.8), (7.9, 1.1, 1.2)):
        canopy.add(dome(r, h, 9, 2, rng, 0.07).translate(rng.uniform(-0.15, 0.15), y, rng.uniform(-0.15, 0.15)))
    return {"TreeTrunk": trunk, "TreeCanopyTiered": canopy}


def tree_round() -> dict:
    rng = rng_for("tree_round")
    canopy = Mesh()
    for cx, cy, cz, r in [(0, 6.0, 0, 2.8), (1.6, 5.2, 0.6, 1.9), (-1.5, 5.4, -0.5, 2.0), (0.3, 7.4, -0.2, 1.8)]:
        canopy.add(blob(r, r * 0.88, r, 30, rng, 0.08).translate(cx, cy, cz))
    return {"TreeCanopyRound": canopy}


def hedge() -> dict:
    rng = rng_for("hedge")
    m = dome(1.25, 1.5, 9, 2, rng, 0.06).scale(1.75, 1, 1)
    return {"HedgeSegment": m}


def hub_pieces() -> dict:
    out = {}
    for k in range(3):
        rng = rng_for(f"cobble{k}")
        pts = []
        w, d = rng.uniform(1.5, 2.0), rng.uniform(1.1, 1.5)
        for i in range(12):
            a = i / 12 * TAU + rng.uniform(-0.15, 0.15)
            rr = 1 + rng.uniform(-0.12, 0.12)
            pts.append([math.cos(a) * w / 2 * rr, 0, math.sin(a) * d / 2 * rr])
            pts.append([math.cos(a) * w / 2 * rr * 0.85, 0.24, math.sin(a) * d / 2 * rr * 0.85])
        for i in range(6):
            a = i / 6 * TAU
            pts.append([math.cos(a) * w * 0.25, 0.32, math.sin(a) * d * 0.25])
        out[f"Cobble{k + 1}"] = hull(pts)
    out["WallBlock"] = bevel_box(3.0, 1.35, 1.6, 0.16)
    pillar = Mesh()
    pillar.add(bevel_box(2.6, 0.7, 2.6, 0.15).translate(0, 0.35, 0))
    pillar.add(bevel_box(2.0, 6.4, 2.0, 0.18).translate(0, 3.9, 0))
    pillar.add(bevel_box(2.7, 0.65, 2.7, 0.15).translate(0, 7.4, 0))
    out["Pillar"] = pillar
    out["PillarBall"] = blob(0.85, 0.85, 0.85, 40, random.Random(7), 0.0).translate(0, 8.55, 0)
    post = Mesh()
    post.add(cylinder(10, 1.35, 1.2, 0.5))
    post.add(cylinder(10, 1.05, 1.0, 0.35, y0=0.5))
    post.add(cylinder(8, 0.35, 0.32, 2.6, y0=0.85))
    out["ShopPost"] = post
    cup_rings = []
    for y, r in ((0.9, 0.18), (1.2, 0.5), (1.7, 0.85), (2.3, 1.0), (2.45, 1.05)):
        cup_rings.append([[math.cos(a) * r, y, math.sin(a) * r] for a in np.linspace(0, TAU, 10, endpoint=False)])
    trophy = loft(cup_rings)
    trophy.add(cylinder(8, 0.65, 0.55, 0.3)).add(cylinder(6, 0.16, 0.16, 0.7, y0=0.3))
    for side in (1, -1):
        trophy.add(bevel_box(0.5, 0.7, 0.16, 0.05).translate(side * 1.15, 1.95, 0))
    out["Trophy"] = trophy
    rng = rng_for("flower")
    petals = Mesh()
    for i in range(5):
        a = i / 5 * TAU
        petals.add(blob(0.32, 0.08, 0.2, 10, rng, 0.05).translate(0.3, 0, 0).rotate(ry=a).translate(0, 1.1, 0))
    out["FlowerPetals"] = petals
    stem = cylinder(5, 0.05, 0.04, 1.1)
    stem.add(leaf(0.6, 0.3, 0.06, 0.2).rotate(rz=0.9).translate(0, 0.35, 0))
    out["FlowerStem"] = stem
    out["FlowerCentre"] = blob(0.13, 0.08, 0.13, 10, rng).translate(0, 1.15, 0)
    tuft = Mesh()
    for i in range(6):
        tuft.add(leaf(rng.uniform(0.9, 1.4), 0.32, 0.08, rng.uniform(0.15, 0.4)).rotate(rx=-0.25).rotate(ry=i / 6 * TAU + rng.uniform(-0.3, 0.3)))
    out["GrassTuft"] = tuft
    return out


def all_models() -> dict:
    groups = {
        "Axe": axe(),
        "Thorn": thorn_bush(),
        "Blossom": blossom_tree(),
        "Wheat": wheat_fan(),
        "Cactus": cactus(),
        "Onion": onion(),
        "Reeds": reeds(),
        "Crystal": crystal(),
        "Pod": spike_pod(),
        "Shroom": shroom(),
        "Coral": coral(),
        "TreeTiered": tree_tiered(),
        "TreeRound": tree_round(),
        "Hedge": hedge(),
        "Hub": hub_pieces(),
    }
    return groups
