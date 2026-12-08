"""Axe Through mesh set (v2), modelled after the trailer (docs/VIDEO_BREAKDOWN.md).

Each model is split into single-colour pieces; the game colours each piece
with MeshPart.Color, so axe tiers and zone themes can recolour the same mesh.
Detail comes from geometry (bevels, ridges, ribs, lobes) and from extra pieces
in a second tone (highlights, specks, gills). Run gen.py to write
assets/meshes/*.obj, assets/meshes/manifest.json and src/shared/MeshData.luau.

Budgets (docs/MESHES.md): axe about 2,000 triangles, zone plants about 900,
trees about 2,500, small props about 300, whole set under 60k.
"""
from __future__ import annotations

import math
import random

import numpy as np

from geom import (Mesh, bevel_box, blob, cylinder, gem, hull, lathe, leaf, loft, lump, orient, slab,
                  tube)

TAU = math.tau


def rng_for(name: str) -> random.Random:
    return random.Random(sum(ord(c) * (i + 1) for i, c in enumerate(name)))


def _dir(az: float, el: float) -> np.ndarray:
    """Unit vector from azimuth (around Y) and elevation (up from the XZ plane)."""
    return np.array([math.cos(az) * math.cos(el), math.sin(el), math.sin(az) * math.cos(el)])


# ---------------------------------------------------------------------------
# Axe: double-bit with crescent blades and horn tips, a bevelled light edge
# band, a raised ridge plate on each face, a riveted socket with a boss and a
# top spike, a dark handle with metal bands, a spiral leather grip wrap and a
# rounded pommel cap. Handle along +Y from 0; blade centre at y = AXE_TOP;
# blades along +-X; thin in Z.
# ---------------------------------------------------------------------------
AXE_TOP = 5.4  # blade centre height
EDGE_U = 0.85  # where the bevelled edge band starts (0 = neck, 1 = cutting edge)


def _blade_xy(side: int, u: float, t: float) -> tuple:
    v = (t - 0.5) * 2  # -1..1 along the edge
    x_neck, reach, r_neck, half_h = 0.38, 2.42, 0.46, 2.22
    hh = r_neck + (half_h - r_neck) * (u ** 1.85)  # concave flare from the neck
    x = x_neck + reach * u
    x += 0.5 * (u ** 3) * (1 - v * v)  # convex cutting edge
    x -= 0.12 * (u ** 5) * v * v  # horn tips sweep back a touch
    y = AXE_TOP + v * hh
    return (side * x, y)


def _blade_th(u: float, t: float) -> float:
    """Half-thickness of the blade body: thick at the socket, thinning to the
    edge (the primary bevel) and a little toward the horn tips."""
    v = (t - 0.5) * 2
    base = 0.21 + (0.085 - 0.21) * (u / EDGE_U) ** 0.9
    return base * (1 - 0.3 * v * v * u)


def _blade(side: int) -> Mesh:
    return slab(lambda u, t: _blade_xy(side, u * EDGE_U, t), 5, 12, lambda u, t: _blade_th(u * EDGE_U, t))


def _edge(side: int) -> Mesh:
    """Bevelled cutting edge: a wedge from the blade's thickness down to a
    sharp lip, with a steeper micro-bevel on the last stretch (nu = 2 gives
    exactly two facet bands: u = 0 -> 0.5 -> 1)."""
    u0 = EDGE_U - 0.03
    u_mid = u0 + 0.62 * (1 - u0)

    def th(u, t):
        if u <= 0.5:
            start = _blade_th(u0, t) * 0.96
            return start + (0.05 - start) * (u / 0.5)
        return 0.05 + (0.014 - 0.05) * ((u - 0.5) / 0.5)

    def xy(u, t):
        uu = u0 + (u_mid - u0) * (u / 0.5) if u <= 0.5 else u_mid + (1 - u_mid) * ((u - 0.5) / 0.5)
        return _blade_xy(side, uu, t)

    return slab(xy, 2, 12, th)


def _ridge(side: int) -> Mesh:
    """Raised ridge plate on both faces of one blade: a leaf-shaped panel that
    follows the blade's flare, standing proud of the face, with a sharp crest
    down its middle (one closed slab wrapped around the blade)."""
    u0, u1 = 0.04, 0.7

    def half(s):  # plate half-width as a fraction of the local blade half-height
        return max(0.06, 0.6 * math.sin(math.pi * (0.14 + 0.86 * s)) ** 0.75)

    def xy(s, t):
        u = u0 + (u1 - u0) * s
        return _blade_xy(side, u, 0.5 + (t - 0.5) * 2 * half(s) / 2)

    def th(s, t):
        u = u0 + (u1 - u0) * s
        v = (t - 0.5) * 2
        return _blade_th(u, 0.5 + v * half(s) / 2) + 0.012 + 0.04 * (1 - abs(v)) * math.sin(math.pi * (0.1 + 0.9 * s)) ** 0.5

    return slab(xy, 5, 4, th)


def _ring(y: float, r: float, h: float, sides: int, bulge: float = 0.04) -> Mesh:
    """Bevelled metal band around the handle."""
    return lathe([(r, y), (r + bulge, y + h * 0.25), (r + bulge, y + h * 0.75), (r, y + h)], sides)


def _rivet(at, normal, r: float = 0.065) -> Mesh:
    m = lathe([(r, -0.03), (r * 0.72, r * 0.62), (0, r * 0.85)], 6)
    return orient(m, normal, at)


def _wrap(y0: float, y1: float, turns: float, r_at, width: float = 0.17) -> Mesh:
    """Spiral leather strap around the grip: rectangular cross-section, outer
    face proud of the handle, inner face sunk into it."""
    steps = int(turns * 9)
    rings = []
    hw = width / 2
    for i in range(steps + 1):
        s = i / steps
        a = s * turns * TAU
        y = y0 + (y1 - y0) * s
        r = r_at(y)
        rad = np.array([math.cos(a), 0, math.sin(a)])
        up = np.array([0, 1.0, 0])
        p = rad * r + up * y
        rings.append([(p + rad * 0.04 - up * hw).tolist(), (p + rad * 0.065).tolist(),
                      (p + rad * 0.04 + up * hw).tolist(), (p - rad * 0.04 + up * hw).tolist(),
                      (p - rad * 0.04 - up * hw).tolist()])
    return loft(rings)


def axe() -> dict:
    blade, edge, ridge = Mesh(), Mesh(), Mesh()
    for side in (1, -1):
        blade.add(_blade(side))
        edge.add(_edge(side))
        ridge.add(_ridge(side))

    h0, h1 = 0.3, AXE_TOP + 0.9

    def r_at(y):  # handle radius, tapering slightly upward
        return 0.2 + (0.17 - 0.2) * (y - h0) / (h1 - h0)

    handle = lathe([(0.2, h0), (r_at(2.6), 2.6), (0.17, h1)], 10)
    wrap = _wrap(0.62, 2.35, 3.25, r_at)

    metal = Mesh()
    # socket: bevelled block, collars where the handle enters, a boss and rivets
    sw, sh, sd = 0.82, 2.3, 0.6
    metal.add(bevel_box(sw, sh, sd, 0.14).translate(0, AXE_TOP, 0))
    lo, hi = AXE_TOP - sh / 2, AXE_TOP + sh / 2
    metal.add(lathe([(0.22, lo - 0.28), (0.27, lo - 0.2), (0.29, lo - 0.06), (0.29, lo + 0.05)], 8))
    metal.add(lathe([(0.29, hi - 0.05), (0.29, hi + 0.06), (0.27, hi + 0.18), (0.24, hi + 0.24)], 8))
    for face in (1, -1):
        boss = lathe([(0.27, -0.04), (0.25, 0.05), (0.14, 0.11), (0, 0.13)], 8)
        metal.add(orient(boss, (0, 0, face), (0, AXE_TOP, face * (sd / 2 - 0.01))))
        for rx, ry in ((-0.24, 0.78), (0.24, 0.78), (-0.24, -0.78), (0.24, -0.78)):
            metal.add(_rivet((rx, AXE_TOP + ry, face * (sd / 2 - 0.005)), (0, 0, face)))
    # top spike with a collar
    top = AXE_TOP + sh / 2 + 0.2
    metal.add(lathe([(0.27, top), (0.3, top + 0.08), (0.27, top + 0.16), (0.2, top + 0.24), (0.06, top + 0.6),
                     (0, top + 0.68)], 8))
    # grip bands above and below the wrap, and one under the socket
    metal.add(_ring(2.32, r_at(2.32), 0.2, 8))
    metal.add(_ring(0.48, r_at(0.48), 0.18, 8))
    # pommel cap: a rounded knob with a neck
    metal.add(lathe([(0, 0.0), (0.2, 0.02), (0.3, 0.09), (0.33, 0.2), (0.28, 0.31), (0.21, 0.37), (0.22, 0.46)], 9))
    return {"AxeBlade": blade, "AxeEdge": edge, "AxeHandle": handle, "AxeMetal": metal,
            "AxeRidge": ridge, "AxeWrap": wrap}


# ---------------------------------------------------------------------------
# Zone plants. Origin at ground centre; roughly 3-4.5 studs tall; about 900
# triangles per plant, all pieces together.
# ---------------------------------------------------------------------------
def _spike(length: float, radius: float, sides: int = 6) -> Mesh:
    """Cone with a slightly convex flank (two facet bands)."""
    return lathe([(radius, -0.12), (radius * 0.62, length * 0.45), (0, length)], sides)


def _even_dirs(count: int, rng: random.Random, el_min: float = -0.2, jitter: float = 0.25):
    """Roughly even directions over the sphere above elevation el_min
    (Fibonacci spiral, jittered)."""
    out = []
    golden = math.pi * (3 - math.sqrt(5))
    zmin = math.sin(el_min)
    for i in range(count):
        y = 1 - (i + 0.5) / count * (1 - zmin)
        el = math.asin(max(-1, min(1, y))) + rng.uniform(-jitter, jitter) * 0.5
        out.append(_dir(i * golden + rng.uniform(-jitter, jitter), el))
    return out


def _cast(centres, origin, d):
    """Farthest exit point of a ray from origin along d through a union of
    spheres (cx, cy, cz, r), with the outward normal there."""
    o = np.array(origin, dtype=float)
    best, normal = None, d
    for cx, cy, cz, r in centres:
        c = np.array([cx, cy, cz])
        oc = o - c
        b = np.dot(oc, d)
        disc = b * b - (np.dot(oc, oc) - r * r)
        if disc < 0:
            continue
        t = -b + math.sqrt(disc)
        if t > 0 and (best is None or t > best):
            best = t
            normal = (o + d * t - c) / r
    if best is None:
        return None
    return o + d * best, normal


def _on_surface(centres, rng, count, ymin=0.6, el=(-0.1, 1.2)):
    """Random points and outward directions on a set of spheres (cx, cy, cz, r)."""
    out = []
    tries = 0
    while len(out) < count and tries < count * 40:
        tries += 1
        cx, cy, cz, r = centres[rng.randrange(len(centres))]
        d = _dir(rng.uniform(0, TAU), rng.uniform(*el))
        p = np.array([cx, cy, cz]) + d * r
        if p[1] < ymin:
            continue
        # skip points buried inside another sphere
        if any(np.linalg.norm(p - np.array(c[:3])) < c[3] * 0.92 for c in centres if c is not None and c[:3] != (cx, cy, cz)):
            continue
        out.append((p, d))
    return out


def thorn_bush() -> dict:
    """Clustered round green lumps bristling with gold cones; lighter lumps on top."""
    rng = rng_for("thorn")
    centres = [(0, 1.3, 0, 1.38), (0.95, 0.95, 0.35, 0.98), (-0.88, 1.0, -0.38, 1.0), (0.15, 2.15, -0.1, 0.92),
               (-0.4, 0.82, 0.88, 0.82), (0.55, 0.85, -0.9, 0.8)]
    body = Mesh()
    for cx, cy, cz, r in centres:
        body.add(lump(r, r * 0.9, r, rng, 1, 0.09).translate(cx, cy, cz))
    hi = Mesh()
    for cx, cy, cz, r in [(0.35, 2.75, 0.25, 0.48), (-0.3, 2.55, -0.45, 0.42), (1.2, 1.65, 0.5, 0.42),
                          (-1.15, 1.7, -0.25, 0.44)]:
        hi.add(blob(r, r * 0.85, r, 22, rng, 0.1).translate(cx, cy, cz))
    spikes = Mesh()
    for d in _even_dirs(13, rng, el_min=-0.15):
        hit = _cast(centres, (0, 1.2, 0), d)
        if hit is None:
            continue
        p, nrm = hit
        a = d + nrm + np.array([0, 0.45, 0])
        a /= np.linalg.norm(a)
        spikes.add(orient(_spike(rng.uniform(0.95, 1.2), rng.uniform(0.27, 0.32), 5), a, p - a * 0.12))
    return {"ThornBody": body, "ThornSpikes": spikes, "ThornBodyB": hi}


def blossom_tree() -> dict:
    """Leaning trunk with root flare and two branches, a puffy lilac canopy
    sprinkled with lighter blossom specks."""
    rng = rng_for("blossom")
    trunk = tube([(0, -0.1, 0), (0.04, 0.7, 0.02), (0.14, 1.6, 0.06), (0.1, 2.3, 0.02), (0.02, 2.9, 0)],
                 [0.34, 0.25, 0.21, 0.18, 0.14], 7)
    for a in (0.4, 2.5, 4.4):
        d = _dir(a, 0)
        trunk.add(tube([(0, 0.35, 0), (d[0] * 0.35, 0.12, d[2] * 0.35), (d[0] * 0.6, -0.05, d[2] * 0.6)],
                       [0.15, 0.1, 0.05], 5))
    trunk.add(tube([(0.1, 1.5, 0.04), (0.55, 2.1, 0.15), (0.85, 2.7, 0.2)], [0.11, 0.08, 0.05], 5))
    trunk.add(tube([(0.12, 1.9, 0.03), (-0.35, 2.45, -0.18), (-0.55, 2.95, -0.3)], [0.1, 0.07, 0.045], 5))
    canopy = Mesh()
    blobs = [(0.05, 3.05, 0, 1.22), (0.75, 3.35, 0.3, 0.88), (-0.65, 3.4, -0.35, 0.9), (0.15, 3.55, -0.75, 0.8),
             (0, 4.2, 0.05, 0.86)]
    for cx, cy, cz, r in blobs:
        canopy.add(lump(r, r * 0.92, r, rng, 1, 0.1).translate(cx, cy, cz))
    flowers = Mesh()
    for p, d in _on_surface(blobs, rng, 30, ymin=2.6, el=(-0.4, 1.4)):
        g = gem(rng.uniform(0.11, 0.15), rng.uniform(0.07, 0.1), 4, rng, 0.2)
        flowers.add(orient(g, d, p + d * 0.01))
    return {"BlossomTrunk": trunk, "BlossomCanopy": canopy, "BlossomFlowers": flowers}


def wheat_fan() -> dict:
    """Fan of broad gold blades, V-folded so the midrib catches the light;
    the inner, upright blades are a second (darker) tone."""
    rng = rng_for("wheat")
    outer, inner = Mesh(), Mesh()
    n_out = 9
    for i in range(n_out):
        a = i / n_out * TAU + rng.uniform(-0.15, 0.15)
        lf = leaf(rng.uniform(2.7, 3.5), rng.uniform(1.2, 1.5), 0.22, rng.uniform(0.7, 1.1), 5, curl=0.35)
        lf.rotate(rx=-rng.uniform(0.6, 0.95)).rotate(ry=a)
        outer.add(lf)
    for i in range(6):
        a = (i + 0.5) / 6 * TAU + rng.uniform(-0.2, 0.2)
        lf = leaf(rng.uniform(3.4, 4.2), rng.uniform(0.9, 1.15), 0.2, rng.uniform(0.3, 0.55), 5, curl=0.35)
        lf.rotate(rx=-rng.uniform(0.12, 0.35)).rotate(ry=a)
        inner.add(lf)
    base = lathe([(0.58, 0), (0.6, 0.15), (0.48, 0.42), (0.34, 0.55)], 9, rng, 0.04)
    return {"WheatLeaves": outer, "WheatBase": base, "WheatLeavesB": inner}


def cactus() -> dict:
    """Ribbed saguaro with two elbowed arms, pink crown flowers and dots."""
    rng = rng_for("cactus")
    prof = [(0.74, 0), (0.78, 0.25), (0.74, 1.4), (0.68, 2.7), (0.6, 3.15), (0.42, 3.45), (0, 3.6)]
    body = lathe(prof, 16, ribs=0.16)
    for side, h, length in ((1, 1.35, 1.25), (-1, 1.85, 1.0)):
        x = side
        path = [(x * 0.3, h - 0.1, 0), (x * 0.9, h, 0), (x * 1.25, h + 0.12, 0), (x * 1.38, h + 0.45, 0),
                (x * 1.4, h + length, 0), (x * 1.38, h + length + 0.22, 0)]
        body.add(tube(path, [0.33, 0.33, 0.32, 0.31, 0.28, 0.12], 12, ribs=0.15))
    flowers = Mesh()
    for a, tilt in ((0.3, 0.3), (2.4, 0.35), (4.4, 0.25)):
        c = np.array([math.cos(a) * 0.3, 3.5, math.sin(a) * 0.3])
        d = _dir(a, math.pi / 2 - tilt)
        for k in range(5):
            pa = k / 5 * TAU
            petal = blob(0.13, 0.05, 0.08, 8, rng, 0.05).translate(0.12, 0.05, 0).rotate(ry=pa)
            flowers.add(orient(petal, d, c + d * 0.05))
        flowers.add(orient(gem(0.07, 0.08, 4, rng), d, c + d * 0.1))
    for _ in range(9):
        a = rng.uniform(0, TAU)
        y = rng.uniform(0.8, 2.8)
        r = 0.74 + (0.68 - 0.74) * y / 2.7
        flowers.add(orient(gem(0.1, 0.08, 4, rng), _dir(a, 0.2), (math.cos(a) * r, y, math.sin(a) * r)))
    return {"CactusBody": body, "CactusFlowers": flowers}


def onion() -> dict:
    """Plump bulb with layer ridges and a tuft of curling leaves."""
    rng = rng_for("onion")
    prof = [(0, 0.0), (0.45, 0.03), (0.95, 0.24), (1.22, 0.62), (1.28, 1.0), (1.14, 1.45), (0.78, 1.88),
            (0.42, 2.22), (0.24, 2.48), (0.2, 2.62), (0, 2.68)]
    body = lathe(prof, 14, rng, 0.02, ribs=0.05)
    leaves = Mesh()
    for i in range(5):
        lf = leaf(rng.uniform(1.6, 2.3), 0.58, 0.16, rng.uniform(0.45, 0.85), 5, curl=0.45)
        lf.rotate(rx=-0.2).rotate(ry=i * TAU / 5 + 0.4).translate(0, 2.3, 0)
        leaves.add(lf)
    return {"OnionBody": body, "OnionLeaves": leaves}


def reeds() -> dict:
    """Clump of long blades with three cattail heads on stalks."""
    rng = rng_for("reeds")
    blades = Mesh()
    for i in range(10):
        a = rng.uniform(0, TAU)
        r = rng.uniform(0.1, 0.55)
        lf = leaf(rng.uniform(3.4, 4.8), rng.uniform(0.42, 0.62), 0.14, rng.uniform(0.5, 1.3), 5, curl=0.35)
        lf.rotate(ry=rng.uniform(0, TAU)).translate(math.cos(a) * r, 0, math.sin(a) * r)
        blades.add(lf)
    heads = Mesh()
    for i in range(3):
        a = i * 2.1
        x, z = math.cos(a) * 0.3, math.sin(a) * 0.3
        y0 = 3.5 + i * 0.25
        blades.add(tube([(x * 0.6, 0, z * 0.6), (x * 0.85, y0 * 0.5, z * 0.85), (x, y0 + 0.1, z)], 0.05, 4))
        heads.add(lathe([(0.05, y0), (0.13, y0 + 0.06), (0.17, y0 + 0.28), (0.17, y0 + 0.72), (0.13, y0 + 0.92),
                         (0.04, y0 + 1.0), (0.025, y0 + 1.32), (0, y0 + 1.4)], 7).translate(x, 0, z))
    return {"ReedBlades": blades, "ReedHeads": heads}


def _crystal(h: float, r: float) -> tuple:
    shaft = lathe([(r * 0.82, 0), (r, h * 0.12), (r * 0.96, h * 0.5), (r * 0.93, h * 0.8)], 6)
    tip = lathe([(r * 0.95, h * 0.78), (r * 0.66, h * 0.9), (0, h)], 6)
    return shaft, tip


def crystal() -> dict:
    """Cluster of hexagonal crystals with glowing faceted tips on a dark rock base."""
    rng = rng_for("crystal")
    body, tips = Mesh(), Mesh()
    spec = [(0, 0, 3.7, 0.55, 0.05), (0.72, 0.3, 2.5, 0.4, -0.42), (-0.68, -0.2, 2.7, 0.42, 0.4),
            (0.2, -0.72, 1.9, 0.35, 0.36), (-0.3, 0.72, 1.7, 0.32, -0.32), (0.85, -0.6, 1.1, 0.24, -0.6),
            (-0.95, 0.5, 1.0, 0.22, 0.65)]
    for x, z, h, r, tilt in spec:
        shaft, tip = _crystal(h, r)
        ang, spin = rng.uniform(0, TAU), rng.uniform(0, TAU)
        for m in (shaft, tip):
            m.rotate(ry=spin).rotate(rz=tilt).rotate(ry=ang).translate(x, -0.05, z)
        body.add(shaft)
        tips.add(tip)
    for x, z, r in ((0.3, 0.4, 0.5), (-0.45, -0.5, 0.45), (0.5, -0.25, 0.38)):
        body.add(blob(r, r * 0.55, r, 14, rng, 0.2, flat_bottom=0.1).translate(x, 0.0, z))
    return {"CrystalBody": body, "CrystalTips": tips}


def spike_pod() -> dict:
    """Round pod on a striped stalk; white spikes rise from raised bases."""
    rng = rng_for("pod")
    stalk, bands = Mesh(), Mesh()
    seg = 0.3
    for i in range(7):
        y = i * seg
        r0, r1 = 0.24 - i * 0.008, 0.24 - (i + 1) * 0.008
        if i % 2 == 0:
            stalk.add(cylinder(9, r0, r1, seg + 0.02, y0=y - 0.01))
        else:
            bands.add(lathe([(r0 + 0.008, y), ((r0 + r1) / 2 + 0.04, y + seg * 0.5), (r1 + 0.008, y + seg)], 9))
    c = np.array([0, 2.85, 0])
    body = blob(1.05, 0.96, 1.05, 72, rng, 0.05).translate(*c)
    spikes, bases = Mesh(), Mesh()
    for d in _even_dirs(8, rng, el_min=-0.45, jitter=0.15):
        p = c + d * np.array([1.0, 0.92, 1.0])
        spikes.add(orient(_spike(rng.uniform(0.85, 1.05), 0.22, 6), d, p + d * 0.06))
        bases.add(orient(lathe([(0.36, -0.12), (0.3, 0.06), (0, 0.15)], 6), d, p - d * 0.03))
    spots = Mesh()
    for a, e in ((0.4, -0.1), (2.0, 0.15), (3.7, -0.25), (5.2, 0.1)):
        d = _dir(a, e)
        spots.add(orient(lathe([(0.22, -0.05), (0.17, 0.03), (0, 0.05)], 5), d, c + d * 0.98))
    return {"PodStalk": stalk, "PodBands": bands, "PodBody": body, "PodSpikes": spikes, "PodSpots": spots,
            "PodSpikesBase": bases}


def shroom() -> dict:
    """Toadstool: flared stem, rounded red cap with a rolled rim, fluted gills
    underneath and raised white spots."""
    rng = rng_for("shroom")
    stem = lathe([(0.6, 0), (0.62, 0.12), (0.5, 0.5), (0.44, 1.15), (0.46, 1.6), (0.52, 1.85)], 10, rng, 0.03)
    cap = lathe([(1.4, 1.64), (1.72, 1.72), (1.82, 1.94), (1.72, 2.34), (1.42, 2.74), (0.96, 3.04), (0.46, 3.2),
                 (0, 3.25)], 16, rng, 0.025)
    # gills: a fluted cone just under the cap, ridges alternating in radius and height
    n = 24
    rings = [[[math.cos(i / n * TAU) * 0.48, 1.42, math.sin(i / n * TAU) * 0.48] for i in range(n)],
             [[math.cos(i / n * TAU) * (1.52 if i % 2 else 1.3), 1.58 if i % 2 else 1.64,
               math.sin(i / n * TAU) * (1.52 if i % 2 else 1.3)] for i in range(n)],
             [[math.cos(i / n * TAU) * 1.3, 1.78, math.sin(i / n * TAU) * 1.3] for i in range(n)]]
    gills = loft(rings)
    spots = Mesh()
    for i in range(8):
        a = i / 8 * TAU + rng.uniform(-0.3, 0.3)
        e = rng.uniform(0.3, 0.95) if i < 6 else 1.35
        d = _dir(a, e)
        # point on the cap dome (approx. ellipsoid r 1.8, h 1.45 above y 1.8)
        p = np.array([d[0] * 1.78, 1.82 + d[1] * 1.42, d[2] * 1.78])
        s = rng.uniform(0.24, 0.34)
        spots.add(orient(lathe([(s, -0.06), (s * 0.8, 0.05), (0, 0.08)], 6), d, p))
    return {"ShroomStem": stem, "ShroomCap": cap, "ShroomSpots": spots, "ShroomGills": gills}


def coral() -> dict:
    """Branching coral: curved branches that fork, with round knobbly tips."""
    rng = rng_for("coral")
    branches, tips = Mesh(), Mesh()
    branches.add(lathe([(0.66, 0), (0.62, 0.25), (0.48, 0.6), (0.4, 0.75)], 7, rng, 0.06))

    def arm(p0, d, length, r0, depth):
        d = d / np.linalg.norm(d)
        up = np.array([0, 1.0, 0])
        p1 = p0 + d * length * 0.4
        d2 = d + up * 0.6
        d2 /= np.linalg.norm(d2)
        p2 = p1 + d2 * length * 0.35
        p3 = p2 + (d2 + up * 0.5) / np.linalg.norm(d2 + up * 0.5) * length * 0.3
        branches.add(tube([p0, p1, p2, p3], [r0, r0 * 0.85, r0 * 0.72, r0 * 0.6], 6))
        tips.add(lump(r0 * 1.45, r0 * 1.45, r0 * 1.45, rng, 0, 0.12).translate(*p3))
        if depth:
            side = np.cross(d2, up)
            side /= max(np.linalg.norm(side), 1e-6)
            arm(p1 + d2 * 0.1, d2 + side * rng.choice((-1, 1)) * 0.9, length * 0.55, r0 * 0.7, depth - 1)

    for i in range(6):
        a = i / 6 * TAU + rng.uniform(-0.2, 0.2)
        el = rng.uniform(0.6, 1.0)
        arm(np.array([0, 0.55, 0]), _dir(a, el), rng.uniform(2.3, 3.2), 0.24, 1 if i != 3 else 0)
    return {"CoralBranches": branches, "CoralTips": tips}


# ---------------------------------------------------------------------------
# Scenery
# ---------------------------------------------------------------------------
def _trunk() -> Mesh:
    """Tree trunk with root flare, surface roots and two stubby branches."""
    rng = rng_for("trunk")
    t = lathe([(0.95, 0), (0.74, 0.14), (0.58, 0.45), (0.52, 1.4), (0.45, 3.4), (0.4, 5.2)], 9, rng, 0.04)
    for i in range(5):
        a = i / 5 * TAU + rng.uniform(-0.25, 0.25)
        d = _dir(a, 0)
        t.add(tube([(d[0] * 0.3, 0.75, d[2] * 0.3), (d[0] * 0.75, 0.25, d[2] * 0.75), (d[0] * 1.2, 0.02, d[2] * 1.2),
                    (d[0] * 1.45, -0.12, d[2] * 1.45)], [0.24, 0.2, 0.13, 0.06], 5))
    for a, y, el, length in ((0.6, 3.0, 0.65, 1.7), (3.6, 3.7, 0.75, 1.4)):
        d = _dir(a, el)
        p0 = np.array([0, y, 0])
        t.add(tube([p0, p0 + d * length * 0.5 + np.array([0, 0.1, 0]), p0 + d * length + np.array([0, 0.35, 0])],
                   [0.22, 0.15, 0.09], 6))
    return t


def _tier(r: float, h: float, y: float, rng: random.Random, sides: int = 18) -> Mesh:
    """Puffy canopy tier with an overhanging lip: tucked-in underside, a
    bulging rim, then a rounded dome; lobed outline so tiers aren't circles."""
    lobes = [(3, 0.07, rng.uniform(0, TAU)), (5, 0.045, rng.uniform(0, TAU))]
    prof = [(r * 0.5, y - 0.4), (r * 0.9, y - 0.12), (r * 1.0, y + 0.18), (r * 0.97, y + h * 0.36),
            (r * 0.82, y + h * 0.62), (r * 0.56, y + h * 0.84), (r * 0.26, y + h * 0.97), (0, y + h)]
    return lathe(prof, sides, rng, 0.05, stagger=True, lobes=lobes)


def tree_tiered() -> dict:
    """Trailer hub tree: stacked puffy tiers with overhangs; the top tiers are
    a lighter tone (TreeCanopyTieredB)."""
    rng = rng_for("tree_tiered")
    canopy, light = Mesh(), Mesh()
    tiers = ((3.5, 3.1, 2.5), (5.0, 2.65, 2.3), (6.45, 2.05, 2.0), (7.7, 1.4, 1.6))
    for i, (y, r, h) in enumerate(tiers):
        m = _tier(r, h, y, rng, 18 if i < 2 else 14)
        m.translate(rng.uniform(-0.2, 0.2), 0, rng.uniform(-0.2, 0.2))
        (canopy if i < 2 else light).add(m)
    return {"TreeTrunk": _trunk(), "TreeCanopyTiered": canopy, "TreeCanopyTieredB": light}


def tree_round() -> dict:
    """Puffy round canopy of flat-bottomed lumps, lighter lumps on the crown."""
    rng = rng_for("tree_round")
    canopy, light = Mesh(), Mesh()
    for cx, cy, cz, r in [(0, 6.0, 0, 2.8), (1.7, 5.2, 0.6, 1.9), (-1.6, 5.4, -0.5, 2.0), (0.3, 7.3, -0.2, 1.9),
                          (-0.4, 5.0, 1.6, 1.7), (0.6, 5.3, -1.6, 1.7)]:
        canopy.add(blob(r, r * 0.86, r, 64, rng, 0.07, flat_bottom=0.55).translate(cx, cy, cz))
    for cx, cy, cz, r in [(0.6, 8.3, 0.3, 1.15), (-0.9, 7.6, -0.7, 1.05), (1.7, 6.6, 0.9, 1.0), (-1.6, 6.5, 0.9, 0.95)]:
        light.add(blob(r, r * 0.8, r, 36, rng, 0.08, flat_bottom=0.4).translate(cx, cy, cz))
    return {"TreeCanopyRound": canopy, "TreeCanopyRoundB": light}


def hedge() -> dict:
    """Soft, lumpy hedge segment (about 4.4 x 2.5 x 1.5), lighter top lumps."""
    rng = rng_for("hedge")
    m = Mesh()
    for cx, r, h in ((-1.35, 0.95, 1.3), (-0.4, 1.12, 1.48), (0.6, 1.08, 1.42), (1.42, 0.9, 1.25)):
        m.add(blob(r, h, 1.2, 30, rng, 0.07, flat_bottom=0.0).translate(cx, 0, rng.uniform(-0.05, 0.05)))
    hi = Mesh()
    for cx, cy, cz, r in ((-0.85, 1.12, 0.3, 0.55), (0.35, 1.22, -0.25, 0.6), (1.2, 1.0, 0.25, 0.48)):
        hi.add(blob(r, r * 0.6, r, 16, rng, 0.1).translate(cx, cy, cz))
    return {"HedgeSegment": m, "HedgeSegmentB": hi}


def _cobble(rng: random.Random) -> Mesh:
    pts = []
    w, d = rng.uniform(1.5, 2.0), rng.uniform(1.1, 1.5)
    n = 14
    wob = [(f, rng.uniform(0.03, 0.08), rng.uniform(0, TAU)) for f in (2, 3)]
    for i in range(n):
        a = i / n * TAU + rng.uniform(-0.12, 0.12)
        rr = 1 + sum(amp * math.sin(f * a + ph) for f, amp, ph in wob) + rng.uniform(-0.04, 0.04)
        c, s = math.cos(a), math.sin(a)
        # superellipse outline: squarer than an ellipse, like a laid paver
        sx = math.copysign(abs(c) ** 0.7, c)
        sz = math.copysign(abs(s) ** 0.7, s)
        pts.append([sx * w / 2 * rr, 0, sz * d / 2 * rr])
        pts.append([sx * w / 2 * rr * 0.93, 0.16, sz * d / 2 * rr * 0.93])
    for i in range(6):
        a = i / 6 * TAU + rng.uniform(-0.3, 0.3)
        pts.append([math.cos(a) * w * 0.3, rng.uniform(0.27, 0.33), math.sin(a) * d * 0.3])
    return hull(pts)


def _wall_block(rng: random.Random) -> Mesh:
    """Bevelled stone block (3.0 x 1.35 x 1.6, centred) with chipped corners
    and slightly pillowed faces."""
    hx, hy, hz = 1.5, 0.675, 0.8
    pts = []
    for x in (-1, 1):
        for y in (-1, 1):
            for z in (-1, 1):
                b = rng.uniform(0.12, 0.2)
                chip = rng.random() < 0.35
                c = b + (rng.uniform(0.12, 0.22) if chip else 0)
                pts.append([x * (hx - b), y * hy, z * (hz - b)])
                pts.append([x * hx, y * (hy - b), z * (hz - b)])
                pts.append([x * (hx - b), y * (hy - b), z * hz])
                if chip:  # knock the corner off: pull those three points in
                    for k in (-3, -2, -1):
                        p = pts[k]
                        pts[k] = [p[0] - x * (c - b) * (abs(p[0]) >= hx - 1e-6),
                                  p[1] - y * (c - b) * (abs(p[1]) >= hy - 1e-6),
                                  p[2] - z * (c - b) * (abs(p[2]) >= hz - 1e-6)]
    for z in (-1, 1):  # pillowed front and back
        for x in (-0.45, 0.45):
            pts.append([x * hx * 1.2, rng.uniform(-0.15, 0.15), z * (hz + 0.035)])
    for y in (-1, 1):
        pts.append([rng.uniform(-0.3, 0.3), y * (hy + 0.02), 0])
    return hull(pts)


def _petal(length: float, width: float, rng: random.Random) -> Mesh:
    pts = [[0.02, 0, 0]]
    for s, w, lift in ((0.35, 0.8, 0.02), (0.7, 1.0, 0.05), (0.95, 0.55, 0.08)):
        pts.append([length * s, lift + 0.03, width * w / 2])
        pts.append([length * s, lift + 0.03, -width * w / 2])
        pts.append([length * s, lift - 0.03, width * w / 2 * 0.9])
        pts.append([length * s, lift - 0.03, -width * w / 2 * 0.9])
    pts.append([length * 1.05, 0.1, 0])
    return hull(pts)


def hub_pieces() -> dict:
    out = {}
    for k in range(3):
        out[f"Cobble{k + 1}"] = _cobble(rng_for(f"cobble{k}"))
    out["WallBlock"] = _wall_block(rng_for("wallblock"))
    # pillar: plinth, moulded base, panelled shaft, astragal, capital, cap slab
    pillar = Mesh()
    for w, y0, y1, b in ((2.75, 0.0, 0.5, 0.12), (2.4, 0.5, 0.82, 0.14), (2.0, 0.82, 6.62, 0.16),
                         (2.22, 6.62, 6.86, 0.08), (2.5, 6.86, 7.22, 0.12), (2.8, 7.22, 7.72, 0.14)):
        pillar.add(bevel_box(w, y1 - y0, w, b).translate(0, (y0 + y1) / 2, 0))
    for a in range(4):
        pillar.add(bevel_box(1.3, 4.6, 0.12, 0.05).translate(0, 3.72, 1.02).rotate(ry=a * TAU / 4))
    out["Pillar"] = pillar
    out["PillarBall"] = blob(0.85, 0.85, 0.85, 72, random.Random(7), 0.0).translate(0, 8.55, 0)
    out["ShopPost"] = lathe([(1.35, 0), (1.38, 0.08), (1.32, 0.42), (1.2, 0.5), (1.05, 0.5), (1.06, 0.58), (1.0, 0.85),
                             (0.4, 0.85), (0.36, 0.95), (0.33, 3.3), (0.38, 3.36), (0.38, 3.45), (0, 3.5)], 12)
    # trophy: stepped base, knotted stem, cup with a lip and a dished top, C handles
    trophy = lathe([(0, 0), (0.72, 0), (0.74, 0.1), (0.64, 0.22), (0.44, 0.3), (0.42, 0.4), (0.17, 0.46),
                    (0.14, 0.74), (0.26, 0.82), (0.14, 0.9), (0.2, 1.0), (0.55, 1.12), (0.86, 1.45), (1.0, 1.95),
                    (1.07, 2.35), (1.0, 2.45), (0.88, 2.4), (0, 2.22)], 12)
    for side in (1, -1):
        arc = [(side * (0.95 + 0.42 * math.sin(a)), 1.95 + 0.38 * math.cos(a), 0)
               for a in np.linspace(0.05, math.pi - 0.25, 7)]
        arc = [(side * 0.92, 2.3, 0)] + arc[1:-1] + [(side * 0.85, 1.55, 0)]
        trophy.add(tube(arc, 0.085, 6))
    out["Trophy"] = trophy
    rng = rng_for("flower")
    petals = Mesh()
    for i in range(5):
        petals.add(_petal(0.42, 0.26, rng).rotate(rz=0.25).rotate(ry=i / 5 * TAU).translate(0, 1.08, 0))
    out["FlowerPetals"] = petals
    stem = tube([(0, -0.05, 0), (0.03, 0.4, 0), (0.0, 0.8, 0.02), (0, 1.1, 0)], [0.06, 0.05, 0.045, 0.04], 5)
    stem.add(leaf(0.55, 0.28, 0.06, 0.18, 3, curl=0.4).rotate(rz=0.9).translate(0, 0.32, 0))
    stem.add(leaf(0.45, 0.24, 0.05, 0.15, 3, curl=0.4).rotate(rz=-0.85).rotate(ry=0.5).translate(0, 0.55, 0))
    out["FlowerStem"] = stem
    out["FlowerCentre"] = lump(0.14, 0.09, 0.14, rng, 0, 0.1).translate(0, 1.16, 0)
    tuft = Mesh()
    for i in range(7):
        tuft.add(leaf(rng.uniform(0.9, 1.45), 0.3, 0.08, rng.uniform(0.15, 0.4), 3, curl=0.3)
                 .rotate(rx=-rng.uniform(0.35, 0.6)).rotate(ry=i / 7 * TAU + rng.uniform(-0.3, 0.3)))
    out["GrassTuft"] = tuft
    return out


def props() -> dict:
    """Small extras: ground rocks, a zone grass clump and chop debris."""
    out = {}
    rng = rng_for("rock1")
    out["Rock1"] = blob(0.75, 0.5, 0.6, 20, rng, 0.18, flat_bottom=0.3).translate(0, 0.15, 0)
    rng = rng_for("rock2")
    r2 = blob(1.0, 0.65, 0.8, 22, rng, 0.16, flat_bottom=0.3).translate(-0.2, 0.2, 0)
    r2.add(blob(0.5, 0.36, 0.45, 12, rng, 0.2, flat_bottom=0.3).translate(0.75, 0.1, 0.3))
    out["Rock2"] = r2
    rng = rng_for("zonetuft")
    tuft = Mesh()
    for i in range(4):
        tuft.add(leaf(rng.uniform(0.7, 1.1), 0.28, 0.07, rng.uniform(0.15, 0.35), 2, curl=0.3)
                 .rotate(rx=-rng.uniform(0.4, 0.6)).rotate(ry=i / 4 * TAU + rng.uniform(-0.3, 0.3)))
    out["ZoneTuft"] = tuft
    rng = rng_for("shard")
    pts = []
    for i in range(9):
        a = i / 9 * TAU
        pts.append([math.cos(a) * rng.uniform(0.3, 0.5), rng.uniform(-0.35, 0.35), math.sin(a) * rng.uniform(0.3, 0.5)])
    pts += [[0.05, 0.5, 0.0], [-0.05, -0.45, 0.05]]
    out["Shard"] = hull(pts)  # centred on its origin so it tumbles about its middle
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
        "Props": props(),
    }
    return groups
