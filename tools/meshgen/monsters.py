"""Living plant monsters for Axe Through: one cute critter per zone from zone 3 on.

Same style as models.py: faceted, flat-shaded, chunky, single-colour pieces
that the game tints with MeshPart.Color. Every monster <M> has five pieces:

    <M>Body    main colour (zone theme Main)
    <M>Accent  second colour (zone theme Accent): flower, spots, spikes, sprout...
    <M>Eyes    eye whites (also the little glints and Sniffles' tears)
    <M>Pupils  dark pupils, a separate piece so the game can blink / look
    <M>Mouth   dark mouth

plus the shared MonsterCrown (boss crown, origin at its base centre), SapBlob
(heal pickup, origin at its bottom) and Pea (projectile, origin at its centre).

Units are studs, +Y up, origin = ground centre between the feet; monsters
face -Z (Roblox forward), so the face is on the -Z side. Minions are about
4-5 studs tall at scale 1; bosses are the same mesh scaled about 2.5x.
Budget about 700 triangles per monster. Run gen_monsters.py to write them.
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
class Face:
    """Eyes, pupils, glints and a mouth fitted onto a body mesh."""

    def __init__(self, target: Mesh, centre, *, eye_az=0.36, eye_el=0.22, eye_r=0.5, eye_tall=1.18,
                 pupil=0.56, look=(0.12, -0.08), mouth_el=-0.2, mouth="smile", mouth_w=0.5, mouth_h=0.28,
                 blend=0.45, eye_tilt=0.0):
        self.t, self.c = target, np.array(centre, dtype=float)
        self.eyes, self.pupils, self.mouth = Mesh(), Mesh(), Mesh()
        self.eye_info = []
        for side in (-1, 1):
            d = fdir(side * eye_az, eye_el)
            p, n = surface(target, self.c, d, blend)
            # eye: a big faceted dome, a bit taller than wide
            e = dome(eye_r, eye_r * 0.42, 10, 0.3, 1.0, eye_tall)
            e.rotate(ry=side * eye_tilt)
            put(e, n, p)
            self.eyes.add(e)
            # pupil sits on the eye's front, nudged toward the nose (look) and down
            f = frame(n)
            right, up = f[:3, 0], f[:3, 2]
            off = right * (-side * look[0] * eye_r) + up * (look[1] * eye_r)
            hit = raycast(e, p + n * 0.05, n * eye_r * 0.4 + off)
            q, _ = hit if hit is not None else (p + n * eye_r * 0.42, n)
            pr = eye_r * pupil
            pu = button(pr, pr * 0.28, 8, 0.12, 1.0, 1.12)
            put(pu, n, q - n * 0.035)
            self.pupils.add(pu)
            # glint: tiny white dome on the pupil's upper outer side (part of Eyes)
            gq = q + right * (side * pr * 0.32) + up * (pr * 0.42) + n * (pr * 0.2)
            self.eyes.add(put(button(pr * 0.27, pr * 0.14, 5, 0.08), n, gq))
            self.eye_info.append((p, n))
        md = fdir(0, mouth_el)
        self.mp, self.mn = surface(target, self.c, md, blend)
        self.mouth_w, self.mouth_h = mouth_w, mouth_h
        if mouth == "smile":
            self._smile(mouth_el, mouth_w, mouth_h)
        elif mouth == "open":
            self._open(mouth_el, mouth_w, mouth_h, d_shape=True)
        elif mouth == "o":
            self._open(mouth_el, mouth_w, mouth_h, d_shape=False)

    def _onto(self, el0, x, y, push):
        """Surface point at offset (x right, y up) in studs-ish from the mouth centre."""
        f = frame(self.mn)
        right, up = f[:3, 0], f[:3, 2]
        target = self.mp + right * x + up * y
        d = target - self.c
        p, n = surface(self.t, self.c, d, 0.3)
        return p + n * push

    def _smile(self, el0, w, h):
        path = []
        for i in range(7):
            s = i / 6 * 2 - 1
            path.append(self._onto(el0, s * w, -h * (1 - s * s) + h * 0.5, 0.04))
        self.mouth.add(tube(path, [0.06, 0.08, 0.09, 0.09, 0.09, 0.08, 0.06], 4, roll=math.pi / 4))

    def _open(self, el0, w, h, d_shape):
        pts = []
        n = 12
        for i in range(n):
            a = i / n * TAU
            x, y = math.cos(a) * w, math.sin(a) * h
            if d_shape and y > 0:
                y *= 0.18  # flat-ish top lip: a happy D
            for push in (0.06, -0.25):
                pts.append(self._onto(el0, x, y, push))
        self.mouth.add(hull(pts))

    def pieces(self, name: str) -> dict:
        return {f"{name}Eyes": self.eyes, f"{name}Pupils": self.pupils, f"{name}Mouth": self.mouth}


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
    face = Face(body, (0, 2.7, 0), eye_az=0.38, eye_el=0.26, eye_r=0.5, eye_tall=1.15, mouth_el=-0.12,
                mouth="open", mouth_w=0.4, mouth_h=0.26)
    out = {"WheatlingBody": body, "WheatlingAccent": acc}
    out.update(face.pieces("Wheatling"))
    return out


def prickles() -> dict:
    """Zone 4, cactus: round ribbed cactus ball, arm nubs, a pink flower on top."""
    rng = rng_for("prickles")
    body = lathe([(0, 0.3), (0.95, 0.45), (1.6, 1.1), (1.78, 1.95), (1.6, 2.8), (1.05, 3.45), (0, 3.7)], 14,
                 ribs=0.1)
    acc = Mesh()
    for side in (-1, 1):
        x = side
        body.add(tube([(x * 1.4, 1.95, 0.05), (x * 1.98, 2.05, -0.05), (x * 2.22, 2.42, -0.1),
                       (x * 2.24, 2.75, -0.1)], [0.36, 0.34, 0.31, 0.22], 6))
        body.add(foot(0.5, 0.34, 0.62, x * 0.72, -0.2, rng, -x * 0.25))
        acc.add(button(0.13, 0.08, 5, 0.06).translate(x * 2.24, 2.82, -0.1))  # pink fingertip
    face = Face(body, (0, 2.0, 0), eye_az=0.34, eye_el=0.2, eye_r=0.52, mouth_el=-0.12, mouth="open",
                mouth_w=0.36, mouth_h=0.24)
    acc.add(_flower((0.1, 3.6, -0.15), fdir(0.15, 1.15), 0.5, 5, rng))
    for a, e in ((0.4, 0.3), (1.3, -0.15), (2.3, 0.45), (3.3, 0.05), (4.2, 0.5), (5.0, -0.2)):
        dd = _dir(a, e)
        if dd[2] < -0.3:
            continue
        p, n = surface(body, (0, 2.0, 0), dd, 0.5)
        acc.add(put(button(0.14, 0.09, 5, 0.06), n, p))
    out = {"PricklesBody": body, "PricklesAccent": acc}
    out.update(face.pieces("Prickles"))
    return out


def sniffles() -> dict:
    """Zone 5, onion: plump bulb with layer ridges, sprout hair, teary eyes, waddly feet."""
    rng = rng_for("sniffles")
    body = lathe([(0, 0.32), (0.85, 0.4), (1.5, 0.95), (1.64, 1.65), (1.38, 2.4), (0.82, 3.0), (0.36, 3.45),
                  (0.24, 3.7), (0, 3.76)], 14, rng, 0.015, ribs=0.05)
    for side in (-1, 1):
        body.add(foot(0.52, 0.32, 0.66, side * 0.78, -0.15, rng, -side * 0.55))
    acc = Mesh()
    for a, ln, bend in ((0.5, 1.55, 0.6), (2.6, 1.35, 0.75), (4.5, 1.75, 0.5)):
        lf = leaf(ln, 0.5, 0.16, bend, 4, curl=0.45)
        lf.rotate(rx=-0.3).rotate(ry=a).translate(0, 3.5, 0)
        acc.add(lf)
    face = Face(body, (0, 1.7, 0), eye_az=0.38, eye_el=0.16, eye_r=0.5, eye_tall=1.12, look=(0.05, 0.12),
                mouth_el=-0.2, mouth="o", mouth_w=0.2, mouth_h=0.16)
    # a round tear welling under the outer corner of each eye
    for side, (p, n) in zip((-1, 1), face.eye_info):
        f = frame(n)
        right, up = f[:3, 0], f[:3, 2]
        q = p + right * (side * 0.4) + up * -0.6
        q2, n2 = surface(body, (0, 1.7, 0), q - np.array([0, 1.7, 0]), 0.5)
        s = 0.16
        drop = lathe([(0, -s), (s * 0.85, -s * 0.5), (s * 0.7, s * 0.5), (0, s * 1.6)], 6).scale(1, 1, 0.55)
        drop.apply(frame((0, 1.0, 0), -n2))
        face.eyes.add(drop.translate(*(q2 + n2 * s * 0.2)))
    out = {"SnifflesBody": body, "SnifflesAccent": acc}
    out.update(face.pieces("Sniffles"))
    return out


def cattail_kid() -> dict:
    """Zone 6, reeds: a fat fuzzy cattail head on a skirt of reed blades,
    leafy arms and a stalk tip on top."""
    rng = rng_for("cattail")
    body, acc = Mesh(), Mesh()
    for i in range(6):
        a = i / 6 * TAU + 0.3
        lf = leaf(rng.uniform(2.0, 2.3), 0.72, 0.16, -0.4, 3, curl=0.3)
        lf.rotate(rx=0.16).rotate(ry=-a + math.pi / 2).translate(math.cos(a) * 0.5, 0, math.sin(a) * 0.5)
        body.add(lf)
    for side in (-1, 1):
        body.add(foot(0.46, 0.3, 0.6, side * 0.6, -0.25, rng, -side * 0.2))
        lf = leaf(1.2, 0.8, 0.16, 0.5, 3, curl=0.4)  # leafy arm reaching out and down
        lf.rotate(rx=0.35).rotate(rz=-1.85).translate(1.02, 2.25, -0.05)
        body.add(mirror_x(lf) if side < 0 else lf)
    for a, tilt, ln in ((-0.6, 0.35, 1.5), (0.5, -0.4, 1.7)):
        lf = leaf(ln, 0.42, 0.12, 0.45, 3, curl=0.3)
        lf.rotate(rz=tilt).rotate(ry=math.pi + a).translate(0, 3.7, 0.4)
        body.add(lf)
    head = lathe([(0.55, 1.35), (0.98, 1.6), (1.12, 2.15), (1.12, 3.05), (0.98, 3.7), (0.62, 4.12), (0, 4.24)],
                 11, rng, 0.05, stagger=True)
    acc.add(head)
    body.add(lathe([(0.14, 4.0), (0.1, 4.6), (0.06, 4.95), (0, 5.05)], 5))
    face = Face(head, (0, 2.6, 0), eye_az=0.4, eye_el=0.25, eye_r=0.44, eye_tall=1.2, mouth_el=-0.28,
                mouth="smile", mouth_w=0.34, mouth_h=0.16)
    out = {"CattailKidBody": body, "CattailKidAccent": acc}
    out.update(face.pieces("CattailKid"))
    return out


def gemmy() -> dict:
    """Zone 7, crystal: squat faceted rock critter with glowing crystals on its back."""
    rng = rng_for("gemmy")
    body = lump(1.72, 1.3, 1.5, rng, 1, 0.07, flat_bottom=0.75).translate(0, 1.32, 0.05)
    for side in (-1, 1):
        body.add(foot(0.55, 0.36, 0.62, side * 0.85, -0.55, rng, -side * 0.15))
    acc = Mesh()
    spec = [(0, 0.95, 1.75, 0.36, -0.3), (0.75, 0.55, 1.3, 0.3, -0.7), (-0.8, 0.6, 1.35, 0.3, -0.75),
            (0.35, 1.25, 1.0, 0.26, -0.85), (-0.42, 1.2, 1.05, 0.25, -0.8)]
    for x, z, h, r, tilt in spec:
        c = lathe([(r * 0.8, -0.35), (r, h * 0.12), (r * 0.94, h * 0.7), (0, h)], 6)
        c.rotate(ry=rng.uniform(0, TAU))
        d = np.array([x * 0.5, 1.0, -tilt * 0.9])
        d /= np.linalg.norm(d)
        base = raycast(body, (0, 1.3, 0), np.array([x, 1.2, z]))[0]
        acc.add(orient(c, d, base))
    tip = lathe([(0.17, -0.3), (0.2, 0.08), (0.18, 0.35), (0, 0.6)], 6).rotate(ry=0.3)
    p, n = surface(body, (0, 1.3, 0), fdir(0.12, 1.05), 0.5)
    acc.add(orient(tip, n + np.array([0, 0.6, 0]), p))
    face = Face(body, (0, 1.4, 0), eye_az=0.38, eye_el=0.15, eye_r=0.54, eye_tall=1.12, mouth_el=-0.22,
                mouth="open", mouth_w=0.42, mouth_h=0.26)
    out = {"GemmyBody": body, "GemmyAccent": acc}
    out.update(face.pieces("Gemmy"))
    return out


def peapod() -> dict:
    """Zone 8, spike pod: a standing pea pod (lens-shaped, seams up both sides,
    pointy curled tip) with a round O mouth for spitting peas, leaf arms and
    soft pink nubs on its back."""
    rng = rng_for("peapod")
    prof = [(0, 0.32), (0.75, 0.42), (1.18, 0.95), (1.3, 1.75), (1.22, 2.6), (0.95, 3.35), (0.55, 3.95),
            (0.22, 4.35), (0, 4.6)]
    body = lathe(prof, 12, rng, 0.015, lobes=[(2, 0.1, math.pi / 2)])
    for side in (-1, 1):
        body.add(foot(0.5, 0.32, 0.62, side * 0.66, -0.2, rng, -side * 0.25))
        # seam ridge up each side
        path = [(side * r * 1.1, y, 0.0) for r, y in prof[1:-1:2]]
        body.add(tube(path, 0.1, 4))
    acc = Mesh()
    for k in range(3):  # little leafy cap where the pod meets its stem
        lf = leaf(0.75, 0.45, 0.12, -0.3, 2, curl=0.3)
        lf.rotate(rx=1.2).rotate(ry=k / 3 * TAU + 0.4).translate(0, 4.15, 0)
        acc.add(lf)
    acc.add(tube([(0, 4.3, 0), (0.05, 4.75, 0.08), (0.3, 5.0, 0.12), (0.5, 4.95, 0.1)], [0.12, 0.1, 0.08, 0.06], 4))
    for side in (-1, 1):
        # stubby arms with round mitten hands
        body.add(tube([(side * 1.1, 1.85, 0.0), (side * 1.55, 1.7, -0.1), (side * 1.8, 1.45, -0.2)],
                      [0.26, 0.23, 0.2], 6))
        body.add(blob(0.27, 0.27, 0.27, 12, rng, 0.06).translate(side * 1.85, 1.38, -0.22))
    for a, e in ((1.15, 0.45), (2.0, 0.45), (1.3, -0.3), (1.85, -0.3)):
        dd = _dir(a, e)
        p, n = surface(body, (0, 2.0, 0), dd, 0.5)
        acc.add(orient(spike(0.4, 0.22, 4), n, p))
    face = Face(body, (0, 2.3, 0), eye_az=0.36, eye_el=0.32, eye_r=0.52, eye_tall=1.15, mouth_el=-0.14,
                mouth="o", mouth_w=0.27, mouth_h=0.3)
    lips = torus(0.33, 0.12, 9, 4, 0.85).scale(1, 1, 1.1)
    put(lips, face.mn, face.mp + face.mn * 0.02)
    body.add(lips)
    out = {"PeaPodBody": body, "PeaPodAccent": acc}
    out.update(face.pieces("PeaPod"))
    return out


def bouncy() -> dict:
    """Zone 9, shroom: big red spotted cap, a chubby stem with the face, stubby legs."""
    rng = rng_for("bouncy")
    cap = lathe([(0.9, 2.45), (1.75, 2.55), (2.02, 2.8), (1.9, 3.3), (1.45, 3.92), (0.7, 4.28), (0, 4.35)], 14,
                rng, 0.02)
    acc = Mesh()
    acc.add(lathe([(0.7, 0.4), (1.0, 0.55), (1.18, 1.05), (1.15, 1.85), (0.95, 2.6)], 10, rng, 0.02))
    n = 14
    rings = [[[math.cos(i / n * TAU) * 0.92, 2.42, math.sin(i / n * TAU) * 0.92] for i in range(n)],
             [[math.cos(i / n * TAU) * (1.72 if i % 2 else 1.5), 2.5 if i % 2 else 2.56,
               math.sin(i / n * TAU) * (1.72 if i % 2 else 1.5)] for i in range(n)],
             [[math.cos(i / n * TAU) * 1.5, 2.7, math.sin(i / n * TAU) * 1.5] for i in range(n)]]
    acc.add(loft(rings))
    for side in (-1, 1):
        acc.add(foot(0.46, 0.42, 0.56, side * 0.6, -0.1, rng, -side * 0.2))
    for i in range(7):
        a = i / 6 * TAU + rng.uniform(-0.25, 0.25)
        e = rng.uniform(0.3, 0.75) if i < 6 else 1.45
        p, nn = surface(cap, (0, 2.9, 0), _dir(a, e), 0.5)
        acc.add(put(button(rng.uniform(0.3, 0.4), 0.08, 5, 0.06), nn, p))
    face = Face(acc, (0, 1.5, 0), eye_az=0.4, eye_el=0.25, eye_r=0.42, eye_tall=1.2, pupil=0.62,
                mouth_el=-0.32, mouth="open", mouth_w=0.32, mouth_h=0.2)
    out = {"BouncyBody": cap, "BouncyAccent": acc}
    out.update(face.pieces("Bouncy"))
    return out


def chilly() -> dict:
    """Zone 10, coral: a frosty round blob with branchy coral antlers and rosy cheeks."""
    rng = rng_for("chilly")
    body = lump(1.55, 1.42, 1.4, rng, 1, 0.06).translate(0, 1.78, 0)
    for side in (-1, 1):
        body.add(foot(0.5, 0.32, 0.6, side * 0.72, -0.25, rng, -side * 0.2))
    acc = Mesh()
    for side in (-1, 1):
        p0 = np.array([side * 0.75, 2.85, 0.15])
        p1 = p0 + np.array([side * 0.35, 0.55, 0.05])
        p2 = p1 + np.array([side * 0.2, 0.65, 0.1])
        acc.add(tube([p0 - np.array([side * 0.1, 0.15, 0]), p0, p1, p2], [0.22, 0.2, 0.16, 0.13], 5))
        acc.add(lump(0.24, 0.24, 0.24, rng, 0, 0.12).translate(*p2))
        q1 = p1 + np.array([side * 0.55, 0.3, -0.05])
        acc.add(tube([p1, p1 + np.array([side * 0.3, 0.08, 0]), q1], [0.14, 0.12, 0.1], 5))
        acc.add(lump(0.2, 0.2, 0.2, rng, 0, 0.12).translate(*q1))
        q2 = p0 + np.array([-side * 0.05, 0.7, 0.2])
        acc.add(tube([p0 + np.array([0, 0.2, 0]), q2], [0.12, 0.1], 5))
        acc.add(lump(0.17, 0.17, 0.17, rng, 0, 0.12).translate(*q2))
    face = Face(body, (0, 1.8, 0), eye_az=0.36, eye_el=0.2, eye_r=0.5, eye_tall=1.15, mouth_el=-0.2,
                mouth="smile", mouth_w=0.36, mouth_h=0.18)
    for side in (-1, 1):
        p, n = surface(body, (0, 1.8, 0), fdir(side * 0.64, -0.06), 0.5)
        acc.add(put(button(0.24, 0.06, 7, 0.06, 1.3, 0.8), n, p))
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
    face = Face(main, (0, 2.0, 0), eye_az=0.36, eye_el=0.15, eye_r=0.52, eye_tall=1.15, mouth_el=-0.22,
                mouth="open", mouth_w=0.38, mouth_h=0.24)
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
    face = Face(canopy, (0, 2.95, 0), eye_az=0.36, eye_el=0.06, eye_r=0.5, eye_tall=1.15, mouth_el=-0.32,
                mouth="smile", mouth_w=0.38, mouth_h=0.18)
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
CROWN_Y = {"Wheatling": 3.85, "Prickles": 3.5, "Sniffles": 3.45, "CattailKid": 4.0, "Gemmy": 2.5, "PeaPod": 4.05,
           "Bouncy": 4.2, "Chilly": 3.1, "Bramble": 3.55, "Lilac": 4.4}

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
