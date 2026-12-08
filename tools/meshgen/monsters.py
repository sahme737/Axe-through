"""Living plant monsters for Axe Through: one cartoon villain per zone from zone 3 on.

Same style as models.py: faceted, flat-shaded, chunky, single-colour pieces
that the game tints with MeshPart.Color. Menace ramps by zone: tier 0 grumpy
(Wheatling, Bramble, Lilac), tier 1 mean (Prickles, Sniffles, CattailKid:
heavy brows, toothy grin, fists), tier 2 fierce (Gemmy, PeaPod, Bouncy,
Chilly: fanged jaws, horns/crests, armour, claws, hunched). All-ages cartoon
villains: no blood, no realistic teeth. Every monster <M> has:

    <M>Body    main colour (zone theme Main)
    <M>Accent  second colour (zone theme Accent): flower, crystals, horns, claws...
    <M>Eyes    eye whites (tier 0 also has small glints in this piece)
    <M>Pupils  dark pupils, a separate piece (blink / look / glow red)
    <M>Mouth   dark mouth
    <M>Brows   dark angry brows (they also hide the top of the eye whites)
    <M>Teeth   off-white teeth and fangs (only where used; Prickles' spines too)

plus the shared MonsterCrown (boss crown, origin at its base centre), SapBlob
(heal pickup, origin at its bottom) and Pea (projectile, origin at its centre).

Units are studs, +Y up, origin = ground centre between the feet; monsters
face -Z (Roblox forward), so the face is on the -Z side. Minions are about
4-5 studs tall at scale 1; bosses are the same mesh scaled about 2.5x.
Budget about 900 triangles per monster. Run gen_monsters.py to write them.
"""
from __future__ import annotations

import math
import random

import numpy as np

from geom import Mesh, blob, gem, hull, lathe, leaf, loft, lump, orient, tube

TAU = math.tau


def rng_for(name: str) -> random.Random:
    return random.Random(sum(ord(c) * (i + 1) for i, c in enumerate(name)))


def fdir(az: float, el: float) -> np.ndarray:
    """Direction az radians to the monster's right (+X) of straight ahead (-Z),
    el radians up."""
    return np.array([math.sin(az) * math.cos(el), math.sin(el), -math.cos(az) * math.cos(el)])


def _dir(az: float, el: float) -> np.ndarray:
    return np.array([math.cos(az) * math.cos(el), math.sin(el), math.sin(az) * math.cos(el)])


# --- placing things on a surface ---------------------------------------------
def frame(n, up_hint=(0, 1.0, 0)) -> np.ndarray:
    """4x4 rotation: local +Y -> n, local +Z -> 'up' along the surface,
    local +X -> the remaining axis (right-handed)."""
    n = np.array(n, dtype=float)
    n /= np.linalg.norm(n)
    u = np.array(up_hint, dtype=float)
    u = u - np.dot(u, n) * n
    if np.linalg.norm(u) < 1e-6:
        u = np.array([0, 0, 1.0]) - n[2] * n
    u /= np.linalg.norm(u)
    r = np.cross(n, u)  # x = y cross z
    M = np.eye(4)
    M[:3, 0], M[:3, 1], M[:3, 2] = r, n, u
    return M


def put(m: Mesh, n, at, up_hint=(0, 1.0, 0)) -> Mesh:
    m.apply(frame(n, up_hint))
    return m.translate(*at)


def raycast(m: Mesh, origin, d):
    """Farthest hit of a ray (from inside the mesh) with m: (point, face normal)."""
    pts = np.array(m.v, dtype=float)
    f = np.array(m.f)
    a, b, c = pts[f[:, 0]], pts[f[:, 1]], pts[f[:, 2]]
    o = np.array(origin, dtype=float)
    d = np.array(d, dtype=float) / np.linalg.norm(d)
    e1, e2 = b - a, c - a
    p = np.cross(d, e2)
    det = np.einsum("ij,ij->i", e1, p)
    ok = np.abs(det) > 1e-12
    inv = np.where(ok, 1.0 / np.where(ok, det, 1), 0)
    s = o - a
    u = np.einsum("ij,ij->i", s, p) * inv
    q = np.cross(s, e1)
    v = (q @ d) * inv
    t = np.einsum("ij,ij->i", e2, q) * inv
    hit = ok & (u >= -1e-9) & (v >= -1e-9) & (u + v <= 1 + 1e-9) & (t > 0)
    if not hit.any():
        return None
    i = int(np.argmax(np.where(hit, t, -1)))
    nrm = np.cross(e1[i], e2[i])
    nrm /= np.linalg.norm(nrm)
    if np.dot(nrm, d) < 0:
        nrm = -nrm
    return o + d * t[i], nrm


def surface(m: Mesh, centre, d, blend: float = 0.5):
    """Hit point on m along d from centre, and a smoothed outward normal."""
    p, nrm = raycast(m, centre, d)
    n = nrm * blend + np.array(d) / np.linalg.norm(d) * (1 - blend)
    return p, n / np.linalg.norm(n)


# --- small parts ------------------------------------------------------------
def dome(r: float, t: float, sides: int, depth: float, sx: float = 1.0, sz: float = 1.0) -> Mesh:
    """Faceted button along +Y: a disc of radius r sunk depth below 0 that
    bulges t above it (eyes, pupils, spots). sx/sz stretch it sideways/up."""
    m = lathe([(r, -depth), (r, 0), (r * 0.74, t * 0.68), (0, t)], sides)
    return m.scale(sx, 1, sz)


def button(r: float, t: float, sides: int, depth: float, sx: float = 1.0, sz: float = 1.0) -> Mesh:
    """Lower-poly dome (one bevel ring)."""
    m = lathe([(r, -depth), (r * 0.82, t * 0.7), (0, t)], sides)
    return m.scale(sx, 1, sz)


def torus(R: float, r: float, nu: int, nv: int, sy: float = 1.0) -> Mesh:
    """Closed ring around +Y (lips). sy squashes the tube along Y."""
    m = Mesh()
    for i in range(nu):
        a = i / nu * TAU
        cx, cz = math.cos(a), math.sin(a)
        for j in range(nv):
            b = j / nv * TAU
            rr = R + r * math.cos(b)
            m.v.append([cx * rr, r * math.sin(b) * sy, cz * rr])
    for i in range(nu):
        i2 = (i + 1) % nu
        for j in range(nv):
            j2 = (j + 1) % nv
            a, b, c, d = i * nv + j, i2 * nv + j, i2 * nv + j2, i * nv + j2
            m.f.append((a, c, b))
            m.f.append((a, d, c))
    # orient: first face normal should point away from the ring's core circle
    pts = np.array(m.v)
    a, b, c = m.f[0]
    nrm = np.cross(pts[b] - pts[a], pts[c] - pts[a])
    fc = (pts[a] + pts[b] + pts[c]) / 3
    core = np.array([fc[0], 0, fc[2]])
    core = core / np.linalg.norm(core) * R
    if np.dot(nrm, fc - core) < 0:
        m.f = [(x, z, y) for x, y, z in m.f]
    return m


def foot(rx: float, ry: float, rz: float, x: float, z: float, rng: random.Random, turn: float = 0.0) -> Mesh:
    """Stubby flat-bottomed foot sitting on y = 0, toe toward -Z."""
    m = blob(rx, ry, rz, 13, rng, 0.06, flat_bottom=0.15)
    lo, _ = m.bounds()
    return m.translate(0, -lo[1], -rz * 0.25).rotate(ry=turn).translate(x, 0, z)


def mirror_x(m: Mesh) -> Mesh:
    """Mirror across x = 0 (faces re-wound so they still point outward)."""
    m.v = [[-x, y, z] for x, y, z in m.v]
    m.f = [(a, c, b) for a, b, c in m.f]
    return m


def ground(*pieces: Mesh) -> None:
    """Shift all pieces so the lowest point of all of them sits on y = 0."""
    lo = min(p.bounds()[0][1] for p in pieces if p.v)
    for p in pieces:
        p.translate(0, -lo, 0)


def spike(length: float, radius: float, sides: int = 5, soft: bool = True) -> Mesh:
    """Soft, rounded-tip cone along +Y (never sharp: these are friendly)."""
    if soft:
        return lathe([(radius, -0.1), (radius * 0.72, length * 0.5), (radius * 0.38, length * 0.86),
                      (0, length)], sides)
    return lathe([(radius, -0.1), (radius * 0.62, length * 0.45), (0, length)], sides)


# --- faces --------------------------------------------------------------------
# menace tiers: 0 = grumpy (early zones), 1 = mean, 2 = fierce
TIER = {
    0: {"eye_tall": 1.0, "pupil": 0.5, "sharp": False, "look": (0.12, -0.12), "low": 0.62, "slant": 0.62,
        "thick": 0.34, "glint": True},
    1: {"eye_tall": 0.9, "pupil": 0.4, "sharp": True, "look": (0.16, -0.24), "low": 0.55, "slant": 0.9,
        "thick": 0.44, "glint": False},
    2: {"eye_tall": 0.86, "pupil": 0.34, "sharp": True, "look": (0.18, -0.26), "low": 0.55, "slant": 1.05,
        "thick": 0.5, "glint": False},
}


class Face:
    """Eyes, pupils, angry brows, a mouth and teeth fitted onto a body mesh.

    Brows are dark slabs standing in front of the top of each eye, slanted
    down toward the nose; they hide the top of the eye white, so the eyes read
    as narrowed. Mouth styles: frown, smirk, grin (D shape, a row of blocky
    teeth), jaw (wide open, chunky fangs), o (round cannon)."""

    def __init__(self, target: Mesh, centre, *, tier=0, eye_az=0.36, eye_el=0.22, eye_r=0.5, mouth_el=-0.2,
                 mouth="frown", mouth_w=0.5, mouth_h=0.28, blend=0.45, n_teeth=6, **over):
        cfg = dict(TIER[tier])
        cfg.update(over)
        self.cfg = cfg
        self.t, self.c = target, np.array(centre, dtype=float)
        self.eyes, self.pupils, self.mouth = Mesh(), Mesh(), Mesh()
        self.brows, self.teeth = Mesh(), Mesh()
        self.eye_info = []
        eye_tall = cfg["eye_tall"]
        for side in (-1, 1):
            d = fdir(side * eye_az, eye_el)
            p, n = surface(target, self.c, d, blend)
            e = dome(eye_r, eye_r * 0.42, 10, 0.3, 1.0, eye_tall)
            put(e, n, p)
            self.eyes.add(e)
            f = frame(n)
            right, up = f[:3, 0], f[:3, 2]
            look = cfg["look"]
            off = right * (-side * look[0] * eye_r) + up * (look[1] * eye_r)
            hit = raycast(e, p + n * 0.05, n * eye_r * 0.4 + off)
            q, _ = hit if hit is not None else (p + n * eye_r * 0.42, n)
            pr = eye_r * cfg["pupil"]
            if cfg["sharp"]:
                pu = button(pr, pr * 0.3, 6, 0.12, 0.8, 1.35)  # small, pointy, upright
            else:
                pu = button(pr, pr * 0.28, 8, 0.12, 1.0, 1.12)
            put(pu, n, q - n * 0.035)
            self.pupils.add(pu)
            if cfg["glint"]:
                gq = q + right * (side * pr * 0.32) + up * (pr * 0.42) + n * (pr * 0.2)
                self.eyes.add(put(button(pr * 0.27, pr * 0.14, 5, 0.08), n, gq))
            self._brow(p, n, side, eye_r, eye_tall)
            self.eye_info.append((p, n))
        md = fdir(0, mouth_el)
        self.mp, self.mn = surface(target, self.c, md, blend)
        self.w, self.h = mouth_w, mouth_h
        getattr(self, "_" + mouth)(n_teeth)

    # -- helpers
    def _proj(self, base, n, x, y, push):
        f = frame(n)
        q = base + f[:3, 0] * x + f[:3, 2] * y
        sp, sn = surface(self.t, self.c, q - self.c, 0.3)
        return sp + sn * push, sn

    def _onto(self, x, y, push):
        return self._proj(self.mp, self.mn, x, y, push)[0]

    def _brow(self, p, n, side, r, tall):
        c = self.cfg
        pts = []
        w = r * 1.18
        for t in (-1.0, -0.3, 0.4, 1.0):  # outer -> inner
            x = -side * t * w
            k = (t + 1) / 2
            yb = r * tall * (c["low"] - c["slant"] * k)
            th = r * c["thick"] * (0.6 + 0.5 * k)
            for y in (yb, yb + th):
                for push in (r * 0.42 + 0.09, -0.12):
                    pts.append(self._proj(p, n, x, y, push)[0])
        self.brows.add(hull(pts))

    def _arc(self, ys):
        path = [self._onto((i / 6 * 2 - 1) * self.w, ys(i / 6 * 2 - 1), 0.04) for i in range(7)]
        self.mouth.add(tube(path, [0.07, 0.09, 0.1, 0.1, 0.1, 0.09, 0.07], 4, roll=math.pi / 4))

    def _frown(self, _n):
        h = self.h
        self._arc(lambda s: h * (1 - s * s) - h * 0.5)

    def _smirk(self, _n):
        h = self.h
        self._arc(lambda s: h * ((s + 1) ** 2) / 4 - h * 0.45)

    def _outline(self, top_k):
        pts = []
        for i in range(14):
            a = i / 14 * TAU
            x, y = math.cos(a) * self.w, math.sin(a) * self.h
            if y > 0:
                y *= top_k
            for push in (0.06, -0.28):
                pts.append(self._onto(x, y, push))
        self.mouth.add(hull(pts))

    def _o(self, _n):
        pts = []
        for i in range(12):
            a = i / 12 * TAU
            for push in (0.06, -0.28):
                pts.append(self._onto(math.cos(a) * self.w, math.sin(a) * self.h, push))
        self.mouth.add(hull(pts))

    def _tooth(self, x, y_edge, width, height, down=True, fang=False):
        """Blocky tooth or triangular fang hanging from (x, y_edge) on the mouth's rim."""
        sp, sn = self._proj(self.mp, self.mn, x, y_edge, 0.0)
        s = -1 if down else 1
        pts = []
        for dz in (-0.1, 0.11):
            for xx in (-width / 2, width / 2):
                pts.append([xx, dz, -s * 0.05])
            if fang:
                pts.append([0, dz * 0.7, s * height])
            else:
                for xx in (-width * 0.42, width * 0.42):
                    pts.append([xx, dz * 0.9, s * height])
        m = hull(pts)
        self.teeth.add(put(m, sn, sp + sn * 0.03))

    def _grin(self, n_teeth):
        """Wide D-shaped grin, flat top lip with a row of chunky blocky teeth."""
        w, h = self.w, self.h
        self._outline(0.12)
        top = h * 0.12
        tw = 2 * w * 0.82 / n_teeth
        for i in range(n_teeth):
            x = -w * 0.82 + tw * (i + 0.5)
            self._tooth(x, top, tw * 0.9, h * (0.42 if abs(x) < w * 0.5 else 0.32))
        for x in (-w * 0.28, w * 0.28):  # two bottom teeth poking up
            yb = -h * math.sqrt(max(0.0, 1 - (x / w) ** 2))
            self._tooth(x, yb, tw * 0.8, h * 0.32, down=False)

    def _jaw(self, n_teeth):
        """Big open jaw: two chunky top fangs, two lower fangs, blocky teeth between."""
        w, h = self.w, self.h
        k = 0.4
        self._outline(k)

        def ytop(x):
            return h * k * math.sqrt(max(0.0, 1 - (x / w) ** 2))

        def ybot(x):
            return -h * math.sqrt(max(0.0, 1 - (x / w) ** 2))

        for x in (-w * 0.56, w * 0.56):
            self._tooth(x, ytop(x), w * 0.26, h * 0.78, fang=True)
        for x in (-w * 0.36, w * 0.36):
            self._tooth(x, ybot(x), w * 0.2, h * 0.52, down=False, fang=True)
        for x in (-w * 0.2, 0.0, w * 0.2)[: max(0, n_teeth)]:
            self._tooth(x, ytop(x), w * 0.18, h * 0.3)

    def pieces(self, name: str) -> dict:
        out = {f"{name}Eyes": self.eyes, f"{name}Pupils": self.pupils, f"{name}Mouth": self.mouth,
               f"{name}Brows": self.brows}
        if self.teeth.v:
            out[f"{name}Teeth"] = self.teeth
        return out


# --- body parts ----------------------------------------------------------------
def arm(shoulder, hand, r0: float, r1: float, rng: random.Random, sag: float = -0.2, fist: float = 0.0,
        sides: int = 6) -> Mesh:
    """Chunky arm (tube) from shoulder to hand, sagging a little, with an optional round fist."""
    s, h = np.array(shoulder, dtype=float), np.array(hand, dtype=float)
    mid = (s + h) / 2 + np.array([0, sag, 0])
    m = tube([s, mid, h], [r0, (r0 + r1) / 2, r1], sides)
    if fist:
        m.add(blob(fist, fist * 0.9, fist, 14, rng, 0.08).translate(*h))
    return m


def claws(hand, d, size: float, n: int = 3, spread: float = 0.55) -> Mesh:
    """Cartoon claws / root fingers: n stubby cones fanning out from hand along d."""
    d = np.array(d, dtype=float)
    d /= np.linalg.norm(d)
    side = np.cross(d, [0, 1.0, 0])
    if np.linalg.norm(side) < 1e-6:
        side = np.array([1.0, 0, 0])
    side /= np.linalg.norm(side)
    m = Mesh()
    for i in range(n):
        k = (i - (n - 1) / 2) * spread
        dd = d + side * k + np.array([0, -0.25, 0])
        cone = lathe([(size * 0.32, -0.05), (size * 0.2, size * 0.55), (0, size)], 4)
        m.add(orient(cone, dd, np.array(hand) + dd / np.linalg.norm(dd) * size * 0.2))
    return m


def horn(base, d, length: float, r: float, curl=(0, 1.0, 0), sides: int = 5) -> Mesh:
    """Curved cartoon horn from base along d, curling toward curl, tapering to a blunt point."""
    b, d, c = (np.array(v, dtype=float) for v in (base, d, curl))
    d /= np.linalg.norm(d)
    path = [b - d * 0.15, b + d * length * 0.45, b + d * length * 0.8 + c * length * 0.18,
            b + d * length * 0.95 + c * length * 0.45]
    return tube(path, [r, r * 0.72, r * 0.42, r * 0.08], sides)


def plate(at, n, w: float, h: float, t: float, rng: random.Random) -> Mesh:
    """Armour plate: a thick faceted shield-shaped slab lying on a surface."""
    pts = []
    for i in range(7):
        a = i / 7 * TAU
        x, z = math.cos(a) * w, math.sin(a) * h
        for y in (-0.1, t * (0.6 + 0.4 * (1 - abs(math.cos(a)) * 0.5))):
            pts.append([x * (1 + rng.uniform(-0.08, 0.08)), y, z])
    pts.append([0, t * 1.25, 0])
    return put(hull(pts), n, at)



# --- the roster ------------------------------------------------------------------
def _flower(c, d, petal: float, n: int, rng: random.Random, sides_centre: int = 0) -> Mesh:
    """Little flower: n flat petals around a centre bump, facing d."""
    m = Mesh()
    for k in range(n):
        p = blob(petal, petal * 0.32, petal * 0.6, 8, rng, 0.05).translate(petal, petal * 0.15, 0)
        m.add(orient(p.rotate(rz=0.3).rotate(ry=k / n * TAU), d, c))
    m.add(orient(lump(petal * 0.55, petal * 0.4, petal * 0.55, rng, 0, 0.1), d, np.array(c) + np.array(d) * petal * 0.3))
    return m


def wheatling() -> dict:
    """Zone 3, wheat (the first boss kids meet): a chubby wheat sheaf bundle
    with a tied straw belt and bow, and a fan of soft wheat-ear hair."""
    rng = rng_for("wheatling")
    prof = [(0, 0.3), (1.3, 0.32), (1.42, 0.55), (1.12, 1.25), (1.0, 1.62), (1.4, 2.3), (1.6, 2.95),
            (1.45, 3.6), (0.85, 4.02), (0, 4.1)]
    body = lathe(prof, 16, rng, 0.01, ribs=0.13)
    for side in (-1, 1):
        body.add(foot(0.52, 0.34, 0.64, side * 0.72, -0.2, rng, -side * 0.2))
        body.add(tube([(side * 1.15, 2.2, 0.0), (side * 1.6, 2.0, -0.1), (side * 1.85, 1.75, -0.2)],
                      [0.25, 0.22, 0.19], 6))
        body.add(blob(0.27, 0.27, 0.27, 12, rng, 0.06).translate(side * 1.9, 1.68, -0.22))
    acc = Mesh()
    belt = torus(1.04, 0.17, 10, 4, 1.1)
    acc.add(belt.translate(0, 1.6, 0))
    # bow knot on the belt, off to one side of the tummy
    k = np.array([0.5, 1.6, -1.0])
    acc.add(lump(0.2, 0.18, 0.14, rng, 0, 0.05).translate(*k))
    for side in (-1, 1):
        loop = blob(0.3, 0.2, 0.12, 12, rng, 0.05).rotate(rz=side * 0.35).translate(side * 0.3, 0.05, 0.02)
        acc.add(loop.rotate(ry=0.45).translate(*k))
    # soft wheat-ear hair: plump grain heads fanned over the top
    for a, el, ln in ((-0.95, 0.75, 0.95), (-0.45, 1.05, 1.1), (0.05, 1.3, 1.2), (0.55, 1.05, 1.1),
                      (1.0, 0.75, 0.95), (0.0, 0.9, 1.0)):
        d = np.array([math.sin(a) * math.cos(el), math.sin(el), 0.25 * math.cos(el)])
        d /= np.linalg.norm(d)
        base = np.array([0, 3.75, 0.15]) + d * 0.2
        ear = lathe([(0.1, -0.1), (0.25, ln * 0.3), (0.2, ln * 0.78), (0, ln)], 5, rng, 0.05, stagger=True)
        acc.add(orient(ear, d, base))
    face = Face(body, (0, 2.7, 0), tier=0, eye_az=0.38, eye_el=0.24, eye_r=0.52, mouth_el=-0.1,
                mouth="frown", mouth_w=0.38, mouth_h=0.14)
    out = {"WheatlingBody": body, "WheatlingAccent": acc}
    out.update(face.pieces("Wheatling"))
    return out


def prickles() -> dict:
    """Zone 4, cactus (mean): a squat, wide ribbed cactus brute flexing two
    chunky arms with round fists, off-white spines (in the Teeth piece), a
    pink flower on its head and a wide toothy grin."""
    rng = rng_for("prickles")
    body = lathe([(0, 0.3), (1.1, 0.42), (1.85, 0.95), (2.05, 1.7), (1.9, 2.45), (1.4, 3.05), (0, 3.3)], 14,
                 ribs=0.1)
    acc = Mesh()
    for side in (-1, 1):
        x = side
        body.add(tube([(x * 1.6, 1.9, 0.05), (x * 2.35, 1.95, -0.1), (x * 2.65, 2.45, -0.2),
                       (x * 2.65, 2.95, -0.2)], [0.5, 0.47, 0.44, 0.4], 6))
        body.add(blob(0.55, 0.5, 0.55, 16, rng, 0.08).translate(x * 2.65, 3.15, -0.25))
        body.add(foot(0.62, 0.38, 0.74, x * 0.85, -0.25, rng, -x * 0.3))
    face = Face(body, (0, 1.8, 0), tier=1, eye_az=0.34, eye_el=0.26, eye_r=0.5, mouth_el=-0.16, mouth="grin",
                mouth_w=0.72, mouth_h=0.36, n_teeth=6)
    acc.add(_flower((0.0, 3.25, 0.25), _dir(0, 1.35), 0.42, 5, rng))
    # spines: short cones on the rib ridges, kept off the face
    golden = math.pi * (3 - math.sqrt(5))
    for i in range(16):
        y = 1 - (i + 0.5) / 16 * 1.4
        d = _dir(i * golden + 0.5, math.asin(max(-1, min(1, y))))
        if d[2] < -0.3 and d[1] < 0.65:
            continue
        p, n = surface(body, (0, 1.8, 0), d, 0.6)
        face.teeth.add(orient(spike(0.42, 0.1, 4, soft=False), n, p))
    out = {"PricklesBody": body, "PricklesAccent": acc}
    out.update(face.pieces("Prickles"))
    return out


def sniffles() -> dict:
    """Zone 5, onion (mean): an angry, wide onion bulb with a spiky sprout
    mohawk, stubby fists on its hips and a wide toothy grin."""
    rng = rng_for("sniffles")
    body = lathe([(0, 0.3), (1.0, 0.38), (1.72, 0.9), (1.86, 1.6), (1.6, 2.35), (0.95, 2.95), (0.42, 3.35),
                  (0.26, 3.6), (0, 3.66)], 14, rng, 0.015, ribs=0.06)
    for side in (-1, 1):
        body.add(foot(0.6, 0.36, 0.72, side * 0.9, -0.15, rng, -side * 0.45))
        body.add(arm((side * 1.6, 1.7, 0.05), (side * 2.25, 1.25, -0.25), 0.34, 0.3, rng, -0.05, 0.42))
    acc = Mesh()
    for i, (a, ln, tilt) in enumerate(((0, 1.9, 0.0), (0, 1.5, -0.35), (0, 1.5, 0.35), (math.pi, 1.3, -0.3),
                                       (math.pi, 1.3, 0.3))):
        lf = leaf(ln, 0.48, 0.16, 0.12, 3, curl=0.45)  # stiff, upright sprout spikes
        lf.rotate(rx=-0.1).rotate(rz=tilt).rotate(ry=a).translate(0, 3.35, 0.05)
        acc.add(lf)
    face = Face(body, (0, 1.65, 0), tier=1, eye_az=0.36, eye_el=0.24, eye_r=0.5, mouth_el=-0.16, mouth="grin",
                mouth_w=0.66, mouth_h=0.32, n_teeth=6)
    out = {"SnifflesBody": body, "SnifflesAccent": acc}
    out.update(face.pieces("Sniffles"))
    return out


def cattail_kid() -> dict:
    """Zone 6, reeds (mean): a broad fuzzy cattail head on a skirt of reed
    blades, thick reed-bundle arms with fists, blade spikes on its shoulders
    and back, and a wide toothy grin."""
    rng = rng_for("cattail")
    body, acc = Mesh(), Mesh()
    for i in range(6):
        a = i / 6 * TAU + 0.3
        lf = leaf(rng.uniform(1.8, 2.0), 0.85, 0.18, -0.45, 3, curl=0.3)
        lf.rotate(rx=0.22).rotate(ry=-a + math.pi / 2).translate(math.cos(a) * 0.6, 0, math.sin(a) * 0.6)
        body.add(lf)
    head = lathe([(0.6, 1.2), (1.15, 1.45), (1.32, 2.0), (1.32, 2.85), (1.15, 3.5), (0.7, 3.92), (0, 4.04)],
                 11, rng, 0.05, stagger=True)
    acc.add(head)
    body.add(lathe([(0.15, 3.85), (0.11, 4.4), (0.06, 4.75), (0, 4.85)], 5))
    for side in (-1, 1):
        body.add(foot(0.55, 0.34, 0.68, side * 0.7, -0.25, rng, -side * 0.25))
        body.add(arm((side * 1.15, 2.4, 0.05), (side * 1.95, 1.45, -0.3), 0.32, 0.28, rng, 0.1, 0.42))
        # shoulder blades pointing up and out like spiky pauldrons
        for k, (tilt, ln) in enumerate(((0.55, 1.2), (0.95, 1.0))):
            lf = leaf(ln, 0.42, 0.12, 0.25, 3, curl=0.3)
            lf.rotate(rz=-tilt).translate(1.1, 2.6, 0.2 + 0.25 * k)
            body.add(mirror_x(lf) if side < 0 else lf)
    for a, tilt, ln in ((-0.5, 0.35, 1.5), (0.5, -0.35, 1.6), (0.0, 0.0, 1.8)):
        lf = leaf(ln, 0.42, 0.12, 0.45, 3, curl=0.3)
        lf.rotate(rz=tilt).rotate(ry=math.pi + a).translate(0, 3.5, 0.45)
        body.add(lf)
    face = Face(head, (0, 2.5, 0), tier=1, eye_az=0.38, eye_el=0.28, eye_r=0.46, mouth_el=-0.2, mouth="grin",
                mouth_w=0.62, mouth_h=0.3, n_teeth=5)
    out = {"CattailKidBody": body, "CattailKidAccent": acc}
    out.update(face.pieces("CattailKid"))
    return out


def gemmy() -> dict:
    """Zone 7, crystal (fierce): a hunched rock brute with crystal horns, a
    crystal crest down its back, rock armour plates on its shoulders, crystal
    claws and a big fanged jaw."""
    rng = rng_for("gemmy")
    body = lump(1.95, 1.5, 1.65, rng, 1, 0.07, flat_bottom=0.7).rotate(rx=-0.18).translate(0, 1.55, 0.1)
    acc = Mesh()
    for side in (-1, 1):
        body.add(foot(0.62, 0.4, 0.72, side * 0.95, -0.6, rng, -side * 0.15))
        body.add(arm((side * 1.6, 1.9, -0.1), (side * 2.15, 0.85, -0.75), 0.48, 0.4, rng, 0.0, 0.5))
        p, n = surface(body, (0, 1.6, 0), _dir(math.pi / 2 - side * math.pi / 2, 0.75), 0.5)
        body.add(plate(p, n, 0.75, 0.6, 0.28, rng))  # shoulder armour
        acc.add(claws((side * 2.2, 0.62, -1.05), (side * 0.25, -0.2, -1), 0.55, 3, 0.6))
        hb, hn = surface(body, (0, 1.6, 0), fdir(side * 0.5, 0.95), 0.5)
        acc.add(horn(hb, hn + np.array([side * 0.6, 0.5, 0.3]), 1.15, 0.24, (side * 0.1, 0.4, -0.6), 5))
    spec = [(0, 0.95, 1.9, 0.38, -0.3), (0.72, 0.6, 1.4, 0.3, -0.7), (-0.75, 0.62, 1.45, 0.3, -0.75),
            (0.0, 1.45, 1.3, 0.3, -1.0)]
    for x, z, h, r, tilt in spec:
        c = lathe([(r * 0.8, -0.35), (r, h * 0.12), (r * 0.94, h * 0.7), (0, h)], 6)
        c.rotate(ry=rng.uniform(0, TAU))
        d = np.array([x * 0.5, 1.0, -tilt * 0.9])
        d /= np.linalg.norm(d)
        base = raycast(body, (0, 1.5, 0), np.array([x, 1.2, z]))[0]
        acc.add(orient(c, d, base))
    face = Face(body, (0, 1.6, 0), tier=2, eye_az=0.36, eye_el=0.2, eye_r=0.5, mouth_el=-0.2, mouth="jaw",
                mouth_w=0.78, mouth_h=0.46)
    out = {"GemmyBody": body, "GemmyAccent": acc}
    out.update(face.pieces("Gemmy"))
    return out


def peapod() -> dict:
    """Zone 8, spike pod (fierce): a hunched, armoured pea pod with a round
    cannon mouth and a scowl, thorns down its back, root-claw hands."""
    rng = rng_for("peapod")
    prof = [(0, 0.32), (0.85, 0.42), (1.35, 0.95), (1.5, 1.75), (1.4, 2.6), (1.1, 3.35), (0.65, 3.95),
            (0.26, 4.3), (0, 4.5)]
    body = lathe(prof, 12, rng, 0.015, lobes=[(2, 0.1, math.pi / 2)])
    for side in (-1, 1):
        path = [(side * r * 1.1, y, 0.0) for r, y in prof[1:-1:2]]
        body.add(tube(path, 0.12, 4))  # seam ridge
    for y, r in ((1.35, 1.52), (2.3, 1.47)):  # armour bands
        body.add(torus(r, 0.13, 10, 4, 1.2).translate(0, y, 0))
    body.rotate(rx=-0.16)
    acc = Mesh()
    for side in (-1, 1):
        body.add(foot(0.58, 0.36, 0.7, side * 0.75, -0.3, rng, -side * 0.25))
        body.add(arm((side * 1.3, 2.2, -0.2), (side * 1.95, 1.2, -0.75), 0.3, 0.26, rng, 0.0, 0.32))
        acc.add(claws((side * 2.0, 1.05, -0.95), (side * 0.3, -0.3, -1), 0.5, 3, 0.65))
    for k in range(3):  # leafy cap
        lf = leaf(0.75, 0.45, 0.12, -0.3, 2, curl=0.3)
        lf.rotate(rx=1.2).rotate(ry=k / 3 * TAU + 0.4).translate(0, 4.05, 0.6)
        acc.add(lf)
    for i in range(5):  # thorn crest down the back
        e = 1.25 - i * 0.32
        p, n = surface(body, (0, 2.2, 0), _dir(math.pi / 2, e), 0.5)
        acc.add(orient(spike(0.55 - i * 0.03, 0.2, 4, soft=False), n + np.array([0, 0.3, 0.2]), p))
    face = Face(body, (0, 2.3, 0), tier=2, eye_az=0.36, eye_el=0.32, eye_r=0.5, mouth_el=-0.12, mouth="o",
                mouth_w=0.36, mouth_h=0.36)
    lips = torus(0.42, 0.14, 10, 4, 0.9).scale(1, 1, 1.0)
    put(lips, face.mn, face.mp + face.mn * 0.02)
    body.add(lips)
    out = {"PeaPodBody": body, "PeaPodAccent": acc}
    out.update(face.pieces("PeaPod"))
    return out


def bouncy() -> dict:
    """Zone 9, shroom (fierce): a burly toadstool with its cap pulled low,
    spiky studs and two horns on the cap, root-claw hands and a fanged jaw."""
    rng = rng_for("bouncy")
    cap = lathe([(1.0, 2.75), (1.9, 2.85), (2.15, 3.08), (2.0, 3.5), (1.5, 4.0), (0.7, 4.3), (0, 4.36)], 14,
                rng, 0.02)
    cap.rotate(rx=-0.06)
    acc = Mesh()
    acc.add(lathe([(0.8, 0.4), (1.2, 0.55), (1.38, 1.05), (1.34, 2.0), (1.08, 2.95)], 10, rng, 0.02))
    n = 14
    rings = [[[math.cos(i / n * TAU) * 1.0, 2.32, math.sin(i / n * TAU) * 1.0] for i in range(n)],
             [[math.cos(i / n * TAU) * (1.95 if i % 2 else 1.7), 2.42 if i % 2 else 2.48,
               math.sin(i / n * TAU) * (1.95 if i % 2 else 1.7)] for i in range(n)],
             [[math.cos(i / n * TAU) * 1.7, 2.62, math.sin(i / n * TAU) * 1.7] for i in range(n)]]
    acc.add(loft(rings).translate(0, 0.38, 0).rotate(rx=-0.06))
    for side in (-1, 1):
        acc.add(foot(0.55, 0.46, 0.66, side * 0.7, -0.15, rng, -side * 0.2))
        acc.add(arm((side * 1.15, 1.7, -0.05), (side * 1.85, 0.95, -0.55), 0.3, 0.26, rng, 0.0, 0.34))
        acc.add(claws((side * 1.9, 0.8, -0.75), (side * 0.3, -0.3, -1), 0.5, 3, 0.65))
        hb, hn = surface(cap, (0, 3.0, 0), _dir(math.pi / 2 + side * 1.2, 0.85), 0.5)
        cap.add(horn(hb, hn + np.array([0, 0.6, 0]), 1.0, 0.24, (side * 0.6, 0.2, -0.3), 5))
    for i in range(7):
        a = i / 6 * TAU + rng.uniform(-0.25, 0.25)
        e = rng.uniform(0.3, 0.7) if i < 6 else 1.45
        p, nn = surface(cap, (0, 2.9, 0), _dir(a, e), 0.5)
        acc.add(orient(spike(0.36, 0.26, 5, soft=False), nn, p))
    face = Face(acc, (0, 1.55, 0), tier=2, eye_az=0.4, eye_el=0.24, eye_r=0.46, mouth_el=-0.4, mouth="jaw",
                mouth_w=0.72, mouth_h=0.42)
    out = {"BouncyBody": cap, "BouncyAccent": acc}
    out.update(face.pieces("Bouncy"))
    return out


def chilly() -> dict:
    """Zone 10, coral (fierce): a hunched frost brute with sharp branching
    coral horns, ice-shard armour on its shoulders, claws and a fanged jaw."""
    rng = rng_for("chilly")
    body = lump(1.75, 1.55, 1.55, rng, 1, 0.06).rotate(rx=-0.15).translate(0, 1.85, 0.05)
    acc = Mesh()
    for side in (-1, 1):
        body.add(foot(0.6, 0.38, 0.7, side * 0.85, -0.3, rng, -side * 0.2))
        body.add(arm((side * 1.45, 2.0, -0.1), (side * 2.1, 0.95, -0.7), 0.4, 0.34, rng, 0.0, 0.42))
        acc.add(claws((side * 2.15, 0.75, -0.95), (side * 0.3, -0.3, -1), 0.55, 3, 0.6))
        p0 = np.array([side * 0.85, 3.0, 0.1])
        acc.add(horn(p0, (side * 0.55, 1.0, 0.15), 1.6, 0.24, (side * 0.3, 0.1, 0.5), 5))
        p1 = p0 + np.array([side * 0.45, 0.75, 0.1])
        acc.add(horn(p1, (side * 1.0, 0.45, -0.1), 0.85, 0.14, (0, 1.0, 0), 4))
        p2 = p0 + np.array([side * 0.2, 0.35, 0.05])
        acc.add(horn(p2, (-side * 0.25, 1.0, 0.35), 0.8, 0.13, (0, 0.2, 0.8), 4))
        # ice-shard armour on the shoulder
        sp, sn = surface(body, (0, 1.9, 0), _dir(math.pi / 2 - side * math.pi / 2, 0.55), 0.5)
        for k in range(3):
            g = lathe([(0.2, -0.15), (0.2, 0.15), (0, 0.55 + 0.1 * k)], 4)
            acc.add(orient(g, sn + np.array([0, 0.5 + 0.3 * k, 0.3 * (k - 1)]), sp + np.array([0, 0, 0.3 * (k - 1)])))
    face = Face(body, (0, 1.9, 0), tier=2, eye_az=0.36, eye_el=0.22, eye_r=0.48, mouth_el=-0.2, mouth="jaw",
                mouth_w=0.74, mouth_h=0.44)
    out = {"ChillyBody": body, "ChillyAccent": acc}
    out.update(face.pieces("Chilly"))
    return out



def bramble() -> dict:
    """Zone 11, thorn bush: fluffy round bush with soft gold spikes and leaf feet."""
    rng = rng_for("bramble")
    body = lump(1.5, 1.38, 1.5, rng, 1, 0.08).translate(0, 2.0, 0)
    for cx, cy, cz, r in ((0.95, 1.5, 0.5, 0.95), (-0.95, 1.55, 0.45, 0.95), (0.1, 3.05, 0.35, 0.9)):
        body.add(blob(r, r * 0.92, r, 20, rng, 0.08).translate(cx, cy, cz))
    main = body.copy()
    for side in (-1, 1):
        lf = leaf(1.05, 0.95, 0.3, 0.05, 3, curl=0.15)
        lf.rotate(rx=-math.pi / 2 + 0.05).rotate(ry=side * 0.35).translate(side * 0.65, 0.12, 0.2)
        body.add(lf)
    acc = Mesh()
    golden = math.pi * (3 - math.sqrt(5))
    for i in range(12):
        y = 1 - (i + 0.5) / 12 * 1.25
        d = _dir(i * golden + 1.3, math.asin(max(-1, min(1, y))))
        if d[2] < -0.45 and d[1] < 0.75:
            continue  # keep the face clear
        p, nrm = raycast(main, (0, 2.1, 0.1), d)
        a = d + nrm + np.array([0, 0.35, 0])
        a /= np.linalg.norm(a)
        acc.add(orient(spike(rng.uniform(0.6, 0.78), 0.25, 5), a, p - a * 0.1))
    face = Face(main, (0, 2.0, 0), tier=0, eye_az=0.36, eye_el=0.17, eye_r=0.52, mouth_el=-0.2,
                mouth="frown", mouth_w=0.36, mouth_h=0.14)
    out = {"BrambleBody": body, "BrambleAccent": acc}
    out.update(face.pieces("Bramble"))
    return out


def lilac() -> dict:
    """Zone 12, blossom tree: a walking little tree, round canopy head with the
    face and blossom specks, a stubby stump body on root legs, twig arms
    holding blossoms."""
    rng = rng_for("lilac")
    blobs = [(0, 2.85, 0, 1.45), (0.95, 3.2, 0.45, 0.85), (-0.95, 3.25, 0.4, 0.85), (0.1, 3.95, 0.35, 0.9)]
    canopy = lump(1.45, 1.45 * 0.92, 1.45, rng, 1, 0.08).translate(*blobs[0][:3])
    for cx, cy, cz, r in blobs[1:]:
        canopy.add(blob(r, r * 0.92, r, 18, rng, 0.08).translate(cx, cy, cz))
    body = canopy.copy()
    body.add(lathe([(0.62, 0.45), (0.55, 0.75), (0.5, 1.3), (0.52, 1.8)], 7, rng, 0.04).translate(0, 0, 0.05))
    for side in (-1, 1):
        body.add(tube([(side * 0.25, 0.8, 0.05), (side * 0.55, 0.45, -0.05), (side * 0.65, 0.2, -0.15)],
                      [0.26, 0.24, 0.22], 5))
        body.add(foot(0.46, 0.3, 0.6, side * 0.68, -0.15, rng, -side * 0.2))
        body.add(tube([(side * 0.3, 1.45, 0.05), (side * 0.8, 1.7, 0.0), (side * 1.1, 2.05, -0.1)],
                      [0.15, 0.12, 0.09], 5))
    acc = Mesh()
    fp, fn = surface(canopy, (0, 3.2, 0), fdir(-0.8, 0.55), 0.5)
    acc.add(_flower(fp, fn + np.array([0, 0.4, 0]), 0.36, 5, rng))  # a blossom tucked by its ear
    face = Face(canopy, (0, 2.95, 0), tier=0, eye_az=0.36, eye_el=0.08, eye_r=0.5, mouth_el=-0.3,
                mouth="smirk", mouth_w=0.36, mouth_h=0.16)
    golden = math.pi * (3 - math.sqrt(5))
    n = 0
    for i in range(60):
        y = 1 - (i + 0.5) / 60 * 1.3
        d = _dir(i * golden, math.asin(max(-1, min(1, y))))
        if d[2] < -0.45 and d[1] < 0.6:
            continue
        p, nn = surface(canopy, (0, 3.15, 0.1), d, 0.6)
        acc.add(orient(gem(rng.uniform(0.17, 0.22), rng.uniform(0.09, 0.12), 4, rng, 0.2), nn, p + nn * 0.01))
        n += 1
        if n >= 11:
            break
    out = {"LilacBody": body, "LilacAccent": acc}
    out.update(face.pieces("Lilac"))
    return out



# --- shared pieces ----------------------------------------------------------------
def crown() -> dict:
    """Chunky gold crown for bosses: bevelled band, five rounded points with ball
    tips. Origin at its base centre; sized to sit on a scale-1 monster's head
    (the game scales it with the boss)."""
    rng = rng_for("crown")
    n = 10
    m = lathe([(0.74, 0), (0.8, 0.06), (0.8, 0.3), (0.76, 0.36), (0.82, 0.42), (0.8, 0.5), (0.6, 0.5)], n)
    for k in range(5):
        a = k / 5 * TAU + math.pi / 2
        x, z = math.cos(a), math.sin(a)
        tx = np.array([-z, 0, x])  # tangent
        base = np.array([x, 0, z])
        pts = []
        for s in (-1, 1):
            for r in (0.6, 0.79):
                pts.append(base * r + tx * s * 0.3 + np.array([0, 0.42, 0]))
        for r in (0.66, 0.76):
            pts.append(base * (r + 0.07) + np.array([0, 0.98, 0]))
        m.add(hull(pts))
        m.add(lump(0.13, 0.13, 0.13, rng, 0, 0.05).translate(*(base * 0.78 + np.array([0, 1.06, 0]))))
    return {"MonsterCrown": m}


def sap_blob() -> dict:
    """Glowing sap droplet heal pickup, about 1.2 studs tall, origin at its bottom."""
    m = lathe([(0, 0.0), (0.3, 0.04), (0.46, 0.2), (0.5, 0.42), (0.42, 0.66), (0.26, 0.9), (0.12, 1.08),
               (0, 1.2)], 10, stagger=True)
    return {"SapBlob": m}


def pea() -> dict:
    """Pea projectile, 0.6 studs across, origin at its centre."""
    return {"Pea": lump(0.3, 0.3, 0.3, rng_for("pea"), 1, 0.04)}


# where MonsterCrown's base sits on each head at scale 1 (studs above the ground, measured
# after grounding; the crown's base ring is 1.6 studs across)
CROWN_Y = {"Wheatling": 3.85, "Prickles": 3.1, "Sniffles": 3.4, "CattailKid": 3.85, "Gemmy": 2.85, "PeaPod": 3.75,
           "Bouncy": 4.15, "Chilly": 3.2, "Bramble": 3.55, "Lilac": 4.4}

ROSTER = [  # (name, zone, builder)
    ("Wheatling", 3, wheatling), ("Prickles", 4, prickles), ("Sniffles", 5, sniffles), ("CattailKid", 6, cattail_kid), ("Gemmy", 7, gemmy),
    ("PeaPod", 8, peapod), ("Bouncy", 9, bouncy), ("Chilly", 10, chilly), ("Bramble", 11, bramble),
    ("Lilac", 12, lilac),
]


def all_monsters() -> dict:
    """{group: {piece: Mesh}}; also attaches per-monster face info in all_monsters.info."""
    out = {}
    info = {}
    for name, zone, fn in ROSTER:
        pieces = fn()
        tip = pieces.pop("_mouth_tip", None)
        ground(*pieces.values())
        out[name] = pieces
        body = pieces[f"{name}Body"]
        eyes = pieces[f"{name}Pupils"]
        lo, hi = eyes.bounds()
        mlo, mhi = pieces[f"{name}Mouth"].bounds()
        info[name] = {"zone": zone, "eyeY": round(float((lo[1] + hi[1]) / 2), 2),
                      "eyeZ": round(float(lo[2]), 2), "mouthY": round(float((mlo[1] + mhi[1]) / 2), 2),
                      "mouthZ": round(float(mlo[2]), 2),
                      "crownY": CROWN_Y[name],
                      "height": round(float(max(p.bounds()[1][1] for p in pieces.values())), 2)}
    shared = {}
    for fn in (crown, sap_blob, pea):
        shared.update(fn())
    out["Shared"] = shared
    all_monsters.info = info
    return out
