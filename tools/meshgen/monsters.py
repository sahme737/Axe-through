"""Living plant monsters for Axe Through: one cartoon villain per zone from zone 3 on.

Quality pass: bodies are sculpted as signed distance fields (sculpt.py), so
they are smooth and organic (rounded muscle masses, tapered limbs, hands with
fingers, eyelids carved into the face, lips around a carved mouth) and carry
surface detail in the geometry (cactus ribs, onion layer lines, reed fibres,
pod seams, gills, knobs, leaf clumps, petal clusters). gen_monsters.py writes
them with per-vertex normals so Roblox shades them smoothly; crystals, claws,
spines and teeth keep hard edges through the crease angle.

Menace ramps by zone: tier 0 grumpy (Wheatling, Bramble, Lilac), tier 1 mean
(Prickles, Sniffles, CattailKid), tier 2 fierce (Gemmy, PeaPod, Bouncy,
Chilly). All-ages cartoon villains: no blood, no realistic teeth.
Pieces per monster <M> (the game tints each one):

    <M>Body    main colour (zone theme Main)
    <M>Accent  second colour (zone theme Accent)
    <M>Eyes    eye whites (tier 0 also has small glints in this piece)
    <M>Pupils  dark pupils, separate (blink / look / glow red)
    <M>Mouth   dark mouth interior
    <M>Brows   dark angry brows, lying along the eyelid edge
    <M>Teeth   off-white teeth and fangs (where used; Prickles' spines too)

plus MonsterCrown (origin at its base centre), SapBlob (origin at its
bottom) and Pea (origin at its centre). Units are studs, +Y up, origin =
ground centre between the feet, faces -Z. Budget about 3,000-4,500
triangles per monster.
"""
from __future__ import annotations

import math
import random

import numpy as np

from geom import Mesh, hull, lathe, leaf, lump, orient
from sculpt import (chain, ellipsoid, frame_rot, ground_cut, halfspace, march, mesh, noise3, rotated, round_box,
                    round_cone, scaled, sphere, sym_x, torus, union)

TAU = math.tau
VOX = 0.034  # body voxel size (studs)


def rng_for(name: str) -> random.Random:
    return random.Random(sum(ord(c) * (i + 1) for i, c in enumerate(name)))


def fdir(az: float, el: float) -> np.ndarray:
    """Direction az radians to the monster's right (+X) of straight ahead (-Z), el up."""
    return np.array([math.sin(az) * math.cos(el), math.sin(el), -math.cos(az) * math.cos(el)])


def _dir(az: float, el: float) -> np.ndarray:
    return np.array([math.cos(az) * math.cos(el), math.sin(el), math.sin(az) * math.cos(el)])


def unit(v) -> np.ndarray:
    v = np.array(v, float)
    return v / np.linalg.norm(v)


def Rx(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])


def ground(*pieces: Mesh) -> None:
    lo = min(p.bounds()[0][1] for p in pieces if p.v)
    for p in pieces:
        p.translate(0, -lo, 0)


def theta(P, cx=0.0, cz=0.0):
    return np.arctan2(P[:, 2] - cz, P[:, 0] - cx)


# --- body parts (SDF) -------------------------------------------------------------
def foot(x: float, z: float, s: float = 0.6, turn: float = 0.0):
    """Chunky foot with three rounded toes, sole on y = 0, toes toward -Z."""
    d = np.array([math.sin(turn), 0, -math.cos(turn)])
    side = np.array([-d[2], 0, d[0]])
    c = np.array([x, s * 0.36, z])
    parts = [ellipsoid(c + d * s * 0.1, (s * 0.62, s * 0.5, s * 0.72), frame_rot(side, d))]
    for k in (-1, 0, 1):
        parts.append(sphere(c + d * s * 0.62 + side * k * s * 0.34 + np.array([0, -s * 0.12, 0]), s * 0.26))
    return union(*parts, k=s * 0.18)


def arm(sh, el, wr, r=(0.42, 0.34, 0.28), bicep: float = 0.0):
    """Tapered arm with an elbow; optional rounded bicep mass."""
    parts = [chain([sh, el, wr], list(r), k=0.08)]
    if bicep:
        sh, el = np.array(sh, float), np.array(el, float)
        mid = sh * 0.45 + el * 0.55
        ax = unit(el - sh)
        parts.append(ellipsoid(mid + np.array([0, r[0] * 0.25, 0]), (bicep, bicep * 1.5, bicep),
                               frame_rot(ax, (0, 0, -1))))
    return union(*parts, k=0.15)


def fist(wr, d, s: float):
    """Round fist: palm, a row of four knuckles, and a thumb."""
    wr, d = np.array(wr, float), unit(d)
    R = frame_rot(d, (0, 0, -1) if abs(d[2]) < 0.9 else (0, 1, 0))
    right, up = R[:, 0], R[:, 2]
    c = wr + d * s * 0.6
    parts = [ellipsoid(c, (s * 0.62, s * 0.6, s * 0.56), R)]
    for k in range(4):
        parts.append(sphere(c + d * s * 0.45 + right * (k - 1.5) * s * 0.3 + up * s * 0.2, s * 0.21))
    parts.append(chain([c - right * s * 0.4, c - right * s * 0.6 + up * s * 0.25 + d * s * 0.2], [s * 0.2, s * 0.16]))
    return union(*parts, k=s * 0.15)


def claw_hand(wr, d, s: float, n: int = 3, spread: float = 0.5):
    """Hand with n thick fingers fanning along d; returns (hand SDF, claw SDF list)."""
    wr, d = np.array(wr, float), unit(d)
    R = frame_rot(d, (0, 1, 0) if abs(d[1]) < 0.9 else (0, 0, -1))
    right, up = R[:, 0], R[:, 2]
    palm = wr + d * s * 0.45
    parts = [ellipsoid(palm, (s * 0.55, s * 0.5, s * 0.42), R)]
    claws = []
    for i in range(n):
        k = (i - (n - 1) / 2) * spread
        fd = unit(d + right * k - up * 0.15)
        p0 = palm + fd * s * 0.35
        p1 = p0 + fd * s * 0.45
        p2 = p1 + unit(fd - up * 0.6) * s * 0.35
        parts.append(chain([p0, p1, p2], [s * 0.2, s * 0.17, s * 0.14], k=0.03))
        cd = unit(fd - up * 1.1)
        claws.append(chain([p2 - cd * s * 0.05, p2 + cd * s * 0.3, p2 + cd * s * 0.5 - up * s * 0.08 + fd * s * 0.1],
                           [s * 0.13, s * 0.07, s * 0.012]))
    # thumb
    t0 = palm - right * s * 0.35
    parts.append(chain([t0, t0 - right * s * 0.25 + d * s * 0.3 - up * s * 0.1], [s * 0.18, s * 0.14]))
    return union(*parts, k=s * 0.12), claws


def leaf_cluster(s_body, centre, rng, count, size, ymin=-9.0, avoid_front=0.5):
    """Small smooth leaves scattered over a surface (Body detail)."""
    m = Mesh()
    golden = math.pi * (3 - math.sqrt(5))
    for i in range(count):
        y = 1 - (i + 0.5) / count * 1.6
        d = _dir(i * golden + rng.uniform(-0.2, 0.2), math.asin(max(-1, min(1, y))))
        if d[2] < -avoid_front and d[1] < 0.7:
            continue
        try:
            p, n = march(s_body, centre, d)
        except ValueError:
            continue
        if p[1] < ymin:
            continue
        lf = leaf(size * rng.uniform(0.85, 1.15), size * 0.62, size * 0.12, size * 0.25, 4, curl=0.4)
        lf.rotate(ry=rng.uniform(0, TAU))
        m.add(orient(lf, unit(n + np.array([0, 0.6, 0]) + rng.uniform(-0.2, 0.2)), p - n * 0.05))
    return m


def crystal(h: float, r: float, sides: int = 6) -> Mesh:
    """Faceted crystal: bevelled hexagonal shaft with a pyramid tip (hard edges)."""
    return lathe([(r * 0.78, -0.3), (r, h * 0.1), (r, h * 0.62), (r * 0.82, h * 0.72), (0, h)], sides)


def spine(length: float, r: float) -> Mesh:
    return lathe([(r, -0.05), (r * 0.6, length * 0.4), (0, length)], 5)


# --- faces ----------------------------------------------------------------------------
TIER = {
    0: {"tall": 1.0, "low": 0.55, "slant": 0.32, "brow": (0.055, 0.09), "pupil": 0.5, "sharp": False,
        "look": (0.12, -0.1)},
    1: {"tall": 0.92, "low": 0.36, "slant": 0.5, "brow": (0.07, 0.13), "pupil": 0.4, "sharp": True,
        "look": (0.16, -0.28)},
    2: {"tall": 0.88, "low": 0.28, "slant": 0.6, "brow": (0.085, 0.16), "pupil": 0.34, "sharp": True,
        "look": (0.18, -0.3)},
}


def make_face(body, centre, *, tier, eye_az, eye_el, eye_r, mouth, mw, mh, mouth_el, n_teeth=6,
              lip=0.0, out=None):
    """Fit eyes (in carved sockets, with rounded lids), brows, pupils, a carved
    mouth and teeth onto body. Returns (carved body SDF, face piece SDFs, info)."""
    T = TIER[tier]
    c = np.array(centre, float)
    eyes, sockets, lids, brows, pupils = [], [], [], [], []
    info = {}
    for side in (-1, 1):
        d = fdir(side * eye_az, eye_el)
        p, n = march(body, c, d)
        n = unit(n * 0.5 + d * 0.5)
        R = frame_rot(n)
        right, up = R[:, 0], R[:, 2]
        tall = T["tall"]
        ce = p - n * eye_r * 0.3
        er = np.array([eye_r, eye_r * 0.78, eye_r * tall])
        eye = ellipsoid(ce, er, R)
        eyes.append(eye)
        sockets.append(ellipsoid(ce, er * 1.05 + 0.03, R))
        inner = -side * right
        sl = T["slant"]
        m = unit(up * math.cos(sl) + inner * math.sin(sl))
        h = eye_r * tall * T["low"]
        lid_e = ellipsoid(ce, er * 1.12 + 0.03, R)
        lids.append(lid_e.inter(halfspace(ce + m * h, -m)))
        # brow along the lid edge, from the outer corner to past the inner corner
        a = unit(inner - np.dot(inner, m) * m)
        b = unit(n - np.dot(n, m) * m)
        pts = []
        for t in np.linspace(-1.75, 1.45, 9):
            dv = unit(a * math.sin(t) + b * math.cos(t))
            try:
                q, qn = march(lid_e, ce + m * h, dv, 2.0)
            except ValueError:
                continue
            pts.append(q + m * 0.03 + qn * 0.015)
        r0, r1 = T["brow"]
        rad = [r0 + (r1 - r0) * (i / (len(pts) - 1)) ** 1.3 for i in range(len(pts))]
        brows.append(chain(pts, rad, k=0.02))
        # pupil on the eye front, nudged toward the nose and down
        lx, ly = T["look"]
        pd = unit(n + right * (-side * lx) + up * ly)
        q, qn = march(eye, ce, pd, 2.0)
        pr = eye_r * T["pupil"]
        Rp = frame_rot(qn)
        if T["sharp"]:
            pupils.append(ellipsoid(q - qn * 0.02, (pr * 0.72, 0.07, pr * 1.25), Rp))
        else:
            pupils.append(ellipsoid(q - qn * 0.02, (pr, 0.07, pr * 1.08), Rp))
            gq = q + Rp[:, 0] * side * pr * 0.38 + Rp[:, 2] * pr * 0.42 + qn * 0.035
            eyes.append(sphere(gq, pr * 0.24))
        info.setdefault("eyes", []).append(ce)
    md = fdir(0, mouth_el)
    mp, mn = march(body, c, md)
    mn = unit(mn * 0.4 + md * 0.6)
    R = frame_rot(mn)
    right, up = R[:, 0], R[:, 2]
    info["mouth"] = (mp, mn)
    carved = body.minus(union(*sockets), k=0.05)
    carved = union(carved, *lids, k=0.03)
    teeth = []
    if lip:
        lips = torus(mp + mn * 0.02, mw * 1.05, lip, frame_rot(mn))
        carved = union(carved, lips, k=0.06)

    def surf(x, y):
        q, qn = march(body, c, mp + right * x + up * y - c)
        return q, qn

    if mouth in ("frown", "smirk"):
        pts = []
        for i in range(9):
            s = i / 8 * 2 - 1
            y = mh * (1 - s * s) - mh * 0.5 if mouth == "frown" else mh * ((s + 1) ** 2) / 4 - mh * 0.45
            q, qn = surf(s * mw, y)
            pts.append(q)
        groove = chain(pts, [0.06] + [0.085] * 7 + [0.06], k=0.02)
        carved = carved.minus(groove, k=0.05)
        dark = chain([p - mn * 0.035 for p in pts], [0.05] + [0.07] * 7 + [0.05], k=0.02)
    else:
        if mouth == "grin":
            V = ellipsoid(mp - mn * 0.2, (mw, 0.48, mh), R).inter(halfspace(mp + up * mh * 0.15, up), k=0.04)
        elif mouth == "jaw":
            V = ellipsoid(mp - mn * 0.24, (mw, 0.58, mh), R).inter(halfspace(mp + up * mh * 0.45, up), k=0.05)
        else:  # "o"
            V = ellipsoid(mp - mn * 0.3, (mw, 0.65, mh), R)
        carved = carved.minus(V, k=0.07)
        dark = V.offset(-0.035).inter(body.offset(-0.08))
        if mouth == "grin":
            tw = 2 * mw * 0.8 / n_teeth
            for i in range(n_teeth):
                x = -mw * 0.8 + tw * (i + 0.5)
                th = mh * (0.42 if abs(x) < mw * 0.5 else 0.33)
                q, qn = surf(x, mh * 0.15)
                Rt = frame_rot(qn)
                teeth.append(round_box(q - qn * 0.13 - Rt[:, 2] * (th / 2 - 0.05), (tw * 0.44, 0.08, th / 2), 0.035,
                                       Rt))
            for x in (-mw * 0.3, mw * 0.3):
                yb = -mh * math.sqrt(1 - (x / mw) ** 2) * 0.82
                q, qn = surf(x, yb)
                Rt = frame_rot(qn)
                th = mh * 0.32
                teeth.append(round_box(q - qn * 0.16 + Rt[:, 2] * (th / 2 - 0.05), (tw * 0.4, 0.08, th / 2), 0.035,
                                       Rt))
        elif mouth == "jaw":
            def ytop(x):
                return mh * 0.45 * math.sqrt(max(0.0, 1 - (x / mw) ** 2))

            def ybot(x):
                return -mh * 0.85 * math.sqrt(max(0.0, 1 - (x / mw) ** 2))

            for x in (-mw * 0.56, mw * 0.56):
                q, qn = surf(x, ytop(x))
                Rt = frame_rot(qn)
                top = q - qn * 0.13 + Rt[:, 2] * 0.05
                tip = top - Rt[:, 2] * mh * 0.85 + qn * 0.06
                teeth.append(round_cone(top, tip, mw * 0.13, 0.02))
            for x in (-mw * 0.34, mw * 0.34):
                q, qn = surf(x, ybot(x))
                Rt = frame_rot(qn)
                base = q - qn * 0.15 - Rt[:, 2] * 0.05
                teeth.append(round_cone(base, base + Rt[:, 2] * mh * 0.55 + qn * 0.04, mw * 0.1, 0.02))
            for x in (-mw * 0.2, 0.0, mw * 0.2):
                q, qn = surf(x, ytop(x))
                Rt = frame_rot(qn)
                th = mh * 0.32
                teeth.append(round_box(q - qn * 0.14 - Rt[:, 2] * (th / 2 - 0.05), (mw * 0.085, 0.08, th / 2), 0.03,
                                       Rt))
    parts = {"Eyes": union(*eyes), "Pupils": union(*pupils), "Brows": union(*brows), "Mouth": dark}
    if teeth:
        parts["Teeth"] = union(*teeth)
    return carved, parts, info


FACE_RES = {  # piece: (voxel, target triangles)
    "Eyes": (0.02, 420), "Pupils": (0.012, 160), "Brows": (0.016, 280), "Mouth": (0.022, 220),
    "Teeth": (0.011, 340),
}


def finish(name, body_sdf, body_tris, accent_sdf, accent_tris, face, extra_body=None, extra_accent=None,
           extra_teeth=None, body_vox=VOX) -> dict:
    """Mesh every piece and assemble the dict of named meshes."""
    out = {}
    body = mesh(ground_cut(body_sdf, 0.0), body_vox, body_tris)
    if extra_body is not None:
        body.add(extra_body)
    out[f"{name}Body"] = body
    acc = mesh(accent_sdf, 0.024, accent_tris) if accent_sdf is not None else Mesh()
    if extra_accent is not None:
        acc.add(extra_accent)
    out[f"{name}Accent"] = acc
    for piece, sdf in face.items():
        vox, tris = FACE_RES[piece]
        out[f"{name}{piece}"] = mesh(sdf, vox, tris, smooth=4)
    if extra_teeth is not None:
        out.setdefault(f"{name}Teeth", Mesh()).add(extra_teeth)
    return out


# --- the roster ------------------------------------------------------------------------
def ribs(n, sharp=True, cx=0.0, cz=0.0):
    def g(P):
        c = np.cos(n * theta(P, cx, cz))
        return (np.abs(c) * 2 - 1) if sharp else c
    return g


def grooves(n, width=0.08):
    def g(P):
        s = np.sin(n * theta(P) / 2)
        return -np.exp(-(s * s) / width)
    return g


def wheatling() -> dict:
    """Zone 3, wheat (grumpy, first boss): a chubby wheat sheaf with stalk
    ribs, a tied straw belt and bow, fists on its hips and wheat-ear hair."""
    rng = rng_for("wheatling")
    sheaf = chain([(0, 0.62, 0), (0, 1.62, 0), (0, 2.8, 0), (0, 3.4, 0)], [1.38, 1.0, 1.56, 1.05], k=0.35)
    sheaf = scaled(sheaf, (1.0, 1.0, 0.92))
    sheaf = sheaf.displace(ribs(12, False), 0.03)
    limbs = []
    for side in (-1, 1):
        limbs.append(arm((side * 1.3, 2.45, 0.0), (side * 1.95, 1.95, -0.15), (side * 1.62, 1.45, -0.55),
                         (0.3, 0.26, 0.22), 0.0))
        limbs.append(fist((side * 1.62, 1.45, -0.55), (-side * 0.4, -0.5, -0.3), 0.5))
        limbs.append(foot(side * 0.72, -0.25, 0.6, -side * 0.2))
    body = union(sheaf, *limbs, k=0.12)
    body, face, info = make_face(body, (0, 2.7, 0), tier=0, eye_az=0.38, eye_el=0.24, eye_r=0.5, mouth="frown",
                                 mw=0.38, mh=0.14, mouth_el=-0.08)
    # accent: belt torus, bow, ears of wheat (rows of kernels with awns)
    acc = [torus((0, 1.62, 0), 1.12, 0.18)]
    k = np.array([0.5, 1.62, -1.1])
    acc.append(sphere(k, 0.19))
    for side in (-1, 1):
        acc.append(ellipsoid(k + np.array([side * 0.32, 0.06, -0.02]), (0.3, 0.2, 0.1), frame_rot((0, 0, -1))))
        acc.append(chain([k, k + np.array([side * 0.2, -0.42, -0.05])], [0.08, 0.06]))
    for a, el, ln in ((-0.95, 0.75, 1.0), (-0.45, 1.05, 1.15), (0.05, 1.3, 1.25), (0.55, 1.05, 1.15),
                      (1.0, 0.75, 1.0), (0.0, 0.9, 1.05)):
        d = unit([math.sin(a) * math.cos(el), math.sin(el), 0.25 * math.cos(el)])
        base = np.array([0, 3.95, 0.15]) + d * 0.1
        R = frame_rot(d, (0, 0, 1))
        acc.append(chain([base - d * 0.2, base + d * ln * 0.2], [0.07, 0.06]))
        for j in range(6):
            t = 0.25 + j * 0.13
            for s in (-1, 1):
                kc = base + d * ln * t + R[:, 0] * s * 0.09 * (1 - j / 9) + R[:, 2] * 0.03
                acc.append(ellipsoid(kc, (0.1, 0.16, 0.09), frame_rot(unit(d + R[:, 0] * s * 0.4), (0, 0, 1))))
        acc.append(chain([base + d * ln * 0.9, base + d * ln * 1.25], [0.03, 0.01]))
    out = finish("Wheatling", body, 2500, union(*acc), 1100, face)
    return out


def prickles() -> dict:
    """Zone 4, cactus (mean): a squat ribbed cactus brute flexing chunky arms
    with fists, spine clusters on its ribs, a pink flower and a toothy grin."""
    rng = rng_for("prickles")
    ball = ellipsoid((0, 1.75, 0), (2.0, 1.55, 1.85)).displace(ribs(14, False), 0.075)
    limbs = []
    for side in (-1, 1):
        limbs.append(arm((side * 1.6, 2.0, 0.0), (side * 2.45, 1.9, -0.15), (side * 2.6, 2.75, -0.25),
                         (0.5, 0.42, 0.36), 0.42))
        limbs.append(fist((side * 2.6, 2.75, -0.25), (0, 1, -0.15), 0.9))
        limbs.append(foot(side * 0.85, -0.3, 0.68, -side * 0.3))
    body = union(ball, *limbs, k=0.18)
    body, face, info = make_face(body, (0, 1.8, 0), tier=1, eye_az=0.33, eye_el=0.27, eye_r=0.48, mouth="grin",
                                 mw=0.72, mh=0.36, mouth_el=-0.17, n_teeth=6)
    # flower (accent)
    acc = []
    fc = np.array([0.0, 3.25, 0.25])
    for k in range(6):
        a = k / 6 * TAU
        dv = np.array([math.cos(a), 0.35, math.sin(a)])
        acc.append(ellipsoid(fc + dv * 0.36, (0.2, 0.08, 0.36), frame_rot((0, 1, 0), dv)))
    acc.append(sphere(fc + np.array([0, 0.1, 0]), 0.2))
    # spine clusters on the rib ridges, kept off the face (Teeth piece: off-white)
    spines = Mesh()
    for kk in range(14):
        a = (kk + 0.0) / 14 * TAU
        for el in ((0.45,) if kk % 2 else (-0.1, 0.9)):
            d = _dir(a, el)
            if d[2] < -0.35 and d[1] < 0.75:
                continue
            p, n = march(ball, (0, 1.75, 0), d)
            for j in range(2):
                sd = unit(n + _dir(j * math.pi + a + 1.2, 0) * 0.4 + np.array([0, 0.2, 0]))
                spines.add(orient(spine(0.46, 0.05), sd, p - n * 0.02))
    out = finish("Prickles", body, 2700, union(*acc), 500, face, extra_teeth=spines)
    return out


def sniffles() -> dict:
    """Zone 5, onion (mean): an angry wide onion bulb with layer lines, a spiky
    sprout mohawk, fists on its hips and a toothy grin."""
    bulb = union(ellipsoid((0, 1.78, 0), (1.85, 1.5, 1.75)),
                 round_cone((0, 2.6, 0), (0, 3.6, 0), 0.75, 0.2), k=0.55)
    bulb = bulb.displace(grooves(12, 0.05), 0.03).displace(ribs(12, False), 0.012)
    limbs = []
    for side in (-1, 1):
        limbs.append(arm((side * 1.55, 1.95, 0.05), (side * 2.25, 1.5, -0.1), (side * 1.95, 1.0, -0.6),
                         (0.36, 0.3, 0.26), 0.3))
        limbs.append(fist((side * 1.95, 1.0, -0.6), (-side * 0.5, -0.4, -0.3), 0.6))
        limbs.append(foot(side * 0.9, -0.15, 0.68, -side * 0.45))
    body = union(bulb, *limbs, k=0.15)
    body, face, info = make_face(body, (0, 1.75, 0), tier=1, eye_az=0.35, eye_el=0.25, eye_r=0.48, mouth="grin",
                                 mw=0.66, mh=0.32, mouth_el=-0.16, n_teeth=6)
    acc = []
    for a, ln, tilt in ((0, 1.9, 0.0), (0, 1.5, -0.38), (0, 1.5, 0.38), (math.pi, 1.3, -0.3), (math.pi, 1.3, 0.3)):
        d = unit([math.sin(tilt) * math.cos(a), 1.0, math.sin(tilt) * math.sin(a) + 0.05])
        base = np.array([0, 3.4, 0.05])
        acc.append(chain([base, base + d * ln * 0.5, base + d * ln], [0.15, 0.11, 0.015], k=0.02))
    out = finish("Sniffles", body, 2200, union(*acc, k=0.08), 700, face)
    return out


def cattail_kid() -> dict:
    """Zone 6, reeds (mean): a broad fuzzy cattail head with fibres, reed
    skirt and blades, thick arms with fists, a toothy grin."""
    rng = rng_for("cattail")
    head = chain([(0, 1.35, 0), (0, 2.1, 0), (0, 3.15, 0), (0, 3.75, 0)], [0.75, 1.3, 1.25, 0.8], k=0.2)
    head = head.displace(ribs(34, False), 0.018).displace(lambda P: noise3(P, 7.0, 5), 0.02)
    limbs = [chain([(0, 3.6, 0), (0, 4.35, 0.02), (0, 4.85, 0.05)], [0.14, 0.09, 0.02])]
    for side in (-1, 1):
        limbs.append(arm((side * 1.0, 2.5, 0.05), (side * 1.75, 2.0, -0.1), (side * 1.95, 1.4, -0.45),
                         (0.34, 0.3, 0.26), 0.3))
        limbs.append(fist((side * 1.95, 1.4, -0.45), (0.1 * side, -1, -0.2), 0.58))
        limbs.append(foot(side * 0.7, -0.25, 0.62, -side * 0.25))
        limbs.append(chain([(side * 0.45, 0.4, -0.1), (side * 0.6, 1.4, 0.0)], [0.28, 0.32]))  # legs
    arms_legs = union(*limbs, k=0.1)
    head2, face, info = make_face(head, (0, 2.5, 0), tier=1, eye_az=0.37, eye_el=0.28, eye_r=0.45, mouth="grin",
                                  mw=0.62, mh=0.3, mouth_el=-0.2, n_teeth=5)
    blades = Mesh()
    for i in range(10):  # reed skirt
        a = i / 10 * TAU + 0.3
        lf = leaf(rng.uniform(1.7, 2.0), 0.7, 0.14, -0.45, 5, curl=0.35)
        lf.rotate(rx=0.25).rotate(ry=-a + math.pi / 2).translate(math.cos(a) * 0.6, 0, math.sin(a) * 0.6)
        blades.add(lf)
    for a, tilt, ln in ((-0.5, 0.35, 1.6), (0.5, -0.35, 1.7), (0.0, 0.0, 1.9), (-1.0, 0.6, 1.3), (1.0, -0.6, 1.3)):
        lf = leaf(ln, 0.4, 0.1, 0.45, 5, curl=0.35)
        lf.rotate(rz=tilt).rotate(ry=math.pi + a).translate(0, 3.4, 0.5)
        blades.add(lf)
    for side in (-1, 1):  # spiky shoulder blades
        for k, (tilt, ln) in enumerate(((0.55, 1.2), (0.95, 1.0))):
            lf = leaf(ln, 0.42, 0.1, 0.25, 6, curl=0.3)
            lf.rotate(rz=-side * tilt).translate(side * 1.1, 2.6, 0.2 + 0.25 * k)
            blades.add(lf)
    out = {}
    pieces = finish("CattailKid", arms_legs, 1000, head2, 1400, face, extra_body=blades, body_vox=0.03)
    out.update(pieces)
    return out


def gemmy() -> dict:
    """Zone 7, crystal (fierce): a hunched rock brute with crystal horns and
    crest, rock shoulder plates, clawed hands and a fanged jaw."""
    rng = rng_for("gemmy")
    rock = union(ellipsoid((0, 1.6, 0.1), (1.95, 1.45, 1.65)), ellipsoid((1.15, 2.25, 0.25), (0.85, 0.7, 0.8)),
                 ellipsoid((-1.15, 2.25, 0.25), (0.85, 0.7, 0.8)), k=0.45)
    rock = rotated(rock, Rx(-0.18), (0, 0.5, 0))
    rock = rock.displace(lambda P: noise3(P, 2.2, 7), 0.06)
    limbs, claws = [], []
    for side in (-1, 1):
        limbs.append(arm((side * 1.55, 2.2, -0.1), (side * 2.2, 1.45, -0.5), (side * 2.2, 0.8, -0.9),
                         (0.55, 0.46, 0.38), 0.45))
        h, cl = claw_hand((side * 2.2, 0.8, -0.9), (side * 0.15, -0.35, -1), 0.55, 3, 0.55)
        limbs.append(h)
        claws += cl
        limbs.append(foot(side * 0.95, -0.6, 0.72, -side * 0.15))
        limbs.append(ellipsoid((side * 1.35, 2.75, 0.35), (0.85, 0.32, 0.75),
                               frame_rot(unit([side * 0.6, 1, 0.2]), (0, 0, -1))).displace(
            lambda P: noise3(P, 4.0, 9), 0.04))  # shoulder plates
    body = union(rock, *limbs, k=0.14)
    body, face, info = make_face(body, (0, 1.7, -0.1), tier=2, eye_az=0.36, eye_el=0.2, eye_r=0.48, mouth="jaw",
                                 mw=0.78, mh=0.46, mouth_el=-0.2)
    gems = Mesh()
    spec = [(0, 0.95, 1.9, 0.38, -0.3), (0.72, 0.6, 1.4, 0.3, -0.7), (-0.75, 0.62, 1.45, 0.3, -0.75),
            (0.0, 1.45, 1.3, 0.3, -1.0), (0.4, 1.2, 0.9, 0.22, -0.9), (-0.42, 1.25, 0.95, 0.22, -0.85)]
    for x, z, h, r, tilt in spec:
        cr = crystal(h, r).rotate(ry=rng.uniform(0, TAU))
        d = unit([x * 0.5, 1.0, -tilt * 0.9])
        base, _ = march(rock, (0, 1.6, 0.1), np.array([x, 1.3, z]))
        gems.add(orient(cr, d, base))
    for side in (-1, 1):  # crystal horns
        hb, hn = march(rock, (0, 1.8, 0), fdir(side * 0.55, 0.95))
        gems.add(orient(crystal(1.2, 0.2).rotate(ry=0.4), unit(hn + np.array([side * 0.7, 0.5, 0.35])), hb))
    out = finish("Gemmy", body, 2300, union(*claws), 400, face, extra_accent=gems)
    return out


def peapod() -> dict:
    """Zone 8, spike pod (fierce): a hunched armoured pea pod with seams, pea
    bulges, a cannon mouth with lips and a scowl, root-claw hands and a
    thorn crest."""
    pod = chain([(0, 0.45, 0), (0, 1.6, 0), (0, 2.9, 0), (0, 3.9, 0), (0, 4.4, 0.05)], [0.95, 1.5, 1.38, 0.72, 0.12],
                k=0.3)
    pod = scaled(pod, (1.0, 1.0, 0.82))
    peas = [sphere((s * 1.0, y, 0.15), 0.55) for s in (-1, 1) for y in (1.25, 2.15, 3.0)]
    seams = [chain([(s * 0.95, 0.6, 0), (s * 1.48, 1.6, 0), (s * 1.38, 2.9, 0), (s * 0.72, 3.9, 0),
                    (s * 0.1, 4.42, 0.05)], 0.07, k=0.02) for s in (-1, 1)]
    bands = [scaled(torus((0, y, 0), r, 0.12), (1.0, 1.0, 0.84)) for y, r in ((1.35, 1.5), (2.35, 1.45))]
    pod = union(pod, *peas, k=0.35)
    pod = union(pod, *seams, *bands, k=0.06)
    pod = rotated(pod, Rx(-0.16), (0, 0.4, 0))
    limbs, claws = [], []
    for side in (-1, 1):
        limbs.append(arm((side * 1.25, 2.3, -0.25), (side * 1.9, 1.75, -0.55), (side * 1.95, 1.15, -0.95),
                         (0.32, 0.27, 0.23), 0.0))
        h, cl = claw_hand((side * 1.95, 1.15, -0.95), (side * 0.2, -0.4, -1), 0.45, 4, 0.42)
        limbs.append(h)
        claws += cl
        limbs.append(foot(side * 0.75, -0.3, 0.64, -side * 0.25))
    body = union(pod, *limbs, k=0.12)
    body, face, info = make_face(body, (0, 2.4, 0), tier=2, eye_az=0.36, eye_el=0.32, eye_r=0.48, mouth="o",
                                 mw=0.36, mh=0.36, mouth_el=-0.12, lip=0.14)
    acc = list(claws)
    for i in range(5):  # thorn crest
        e = 1.25 - i * 0.32
        p, n = march(pod, (0, 2.2, 0), _dir(math.pi / 2, e))
        d = unit(n + np.array([0, 0.3, 0.2]))
        acc.append(round_cone(p - d * 0.1, p + d * (0.6 - i * 0.04), 0.2, 0.015))
    calyx = Mesh()
    for k in range(5):
        lf = leaf(0.85, 0.48, 0.12, -0.3, 6, curl=0.3)
        lf.rotate(rx=1.25).rotate(ry=k / 5 * TAU + 0.4).translate(0, 4.3, 0.45)
        calyx.add(lf)
    out = finish("PeaPod", body, 2500, union(*acc), 700, face, extra_accent=calyx)
    return out


def bouncy() -> dict:
    """Zone 9, shroom (fierce): a burly toadstool with a rolled cap rim, red
    horns, spiky studs, fine gills, root-claw hands and a fanged jaw."""
    rng = rng_for("bouncy")
    cap = ellipsoid((0, 3.1, 0), (2.15, 1.25, 2.15)).inter(halfspace((0, 2.95, 0), (0, -1, 0)), k=0.1)
    cap = union(cap, torus((0, 2.98, 0), 1.98, 0.17), k=0.1)
    horns = []
    for side in (-1, 1):
        b = np.array([side * 1.15, 3.85, 0.25])
        horns.append(chain([b - np.array([0, 0.3, 0]), b + np.array([side * 0.25, 0.45, -0.05]),
                            b + np.array([side * 0.3, 0.9, -0.2]), b + np.array([side * 0.15, 1.2, -0.45])],
                           [0.3, 0.22, 0.13, 0.02], k=0.05))
    cap = union(cap, *horns, k=0.12)
    cap = rotated(cap, Rx(-0.06), (0, 2.9, 0))
    stem = chain([(0, 0.55, 0), (0, 1.35, 0), (0, 2.35, 0), (0, 3.05, 0)], [1.0, 1.38, 1.3, 1.02], k=0.2)
    stem = stem.displace(ribs(26, False), 0.012)
    limbs, claws = [], []
    for side in (-1, 1):
        limbs.append(arm((side * 1.15, 1.85, -0.05), (side * 1.85, 1.3, -0.4), (side * 1.9, 0.85, -0.8),
                         (0.34, 0.28, 0.24), 0.3))
        h, cl = claw_hand((side * 1.9, 0.85, -0.8), (side * 0.2, -0.4, -1), 0.45, 4, 0.42)
        limbs.append(h)
        claws += cl
        limbs.append(foot(side * 0.72, -0.2, 0.66, -side * 0.2))
    stem = union(stem, *limbs, k=0.12)
    stem2, face, info = make_face(stem, (0, 1.6, 0), tier=2, eye_az=0.4, eye_el=0.26, eye_r=0.46, mouth="jaw",
                                  mw=0.72, mh=0.42, mouth_el=-0.38)
    # gills: thin radial plates under the cap
    gills = []
    for i in range(30):
        a = i / 30 * TAU
        dv = np.array([math.cos(a), 0, math.sin(a)])
        gills.append(round_box(dv * 1.5 + np.array([0, 2.92, 0]), (0.5, 0.12, 0.035), 0.03,
                               np.column_stack([dv, [0, 1, 0], np.cross(dv, [0, 1, 0])])))
    gills_sdf = rotated(union(*gills), Rx(-0.06), (0, 2.9, 0))
    studs = Mesh()
    for i in range(9):
        a = i / 8 * TAU + rng.uniform(-0.25, 0.25)
        e = rng.uniform(0.25, 0.7) if i < 8 else 1.45
        p, n = march(cap, (0, 3.2, 0), _dir(a, e))
        studs.add(orient(lathe([(0.24, -0.1), (0.2, 0.08), (0.1, 0.25), (0, 0.42)], 7), n, p))
    acc = union(stem2, gills_sdf, *claws, k=0.0)
    out = finish("Bouncy", cap, 1400, acc, 1700, face, extra_accent=studs)
    return out


def chilly() -> dict:
    """Zone 10, coral (fierce): a hunched frost brute with knobbly branching
    coral horns, ice-shard shoulder armour, clawed hands and a fanged jaw."""
    blob = union(ellipsoid((0, 1.9, 0.05), (1.75, 1.55, 1.55)), ellipsoid((1.05, 2.45, 0.2), (0.75, 0.6, 0.7)),
                 ellipsoid((-1.05, 2.45, 0.2), (0.75, 0.6, 0.7)), k=0.45)
    blob = rotated(blob, Rx(-0.15), (0, 0.5, 0)).displace(lambda P: noise3(P, 3.5, 11), 0.035)
    limbs, claws = [], []
    for side in (-1, 1):
        limbs.append(arm((side * 1.45, 2.15, -0.1), (side * 2.1, 1.5, -0.5), (side * 2.1, 0.9, -0.85),
                         (0.45, 0.38, 0.32), 0.38))
        h, cl = claw_hand((side * 2.1, 0.9, -0.85), (side * 0.15, -0.35, -1), 0.5, 3, 0.55)
        limbs.append(h)
        claws += cl
        limbs.append(foot(side * 0.85, -0.3, 0.68, -side * 0.2))
    body = union(blob, *limbs, k=0.14)
    body, face, info = make_face(body, (0, 1.95, -0.05), tier=2, eye_az=0.36, eye_el=0.22, eye_r=0.46, mouth="jaw",
                                 mw=0.74, mh=0.44, mouth_el=-0.2)
    acc = list(claws)
    for side in (-1, 1):  # knobbly coral horns
        p0 = np.array([side * 0.85, 3.05, 0.15])
        p1 = p0 + np.array([side * 0.45, 0.75, 0.1])
        p2 = p1 + np.array([side * 0.35, 0.75, 0.25])
        acc.append(chain([p0 - np.array([0, 0.3, 0]), p0, p1, p2], [0.28, 0.24, 0.18, 0.03], k=0.05))
        q1 = p1 + np.array([side * 0.75, 0.3, -0.1])
        acc.append(chain([p1, p1 + np.array([side * 0.4, 0.12, 0]), q1], [0.15, 0.11, 0.02], k=0.04))
        q2 = p0 + np.array([-side * 0.1, 0.85, 0.35])
        acc.append(chain([p0 + np.array([0, 0.2, 0]), q2], [0.14, 0.02], k=0.04))
        for kp in (p0 + np.array([side * 0.2, 0.35, 0.05]), p1, p1 + np.array([side * 0.35, 0.1, 0])):
            acc.append(sphere(kp, 0.2))  # knobs at the joints
    shards = Mesh()
    for side in (-1, 1):
        sp, sn = march(blob, (0, 1.9, 0), _dir(math.pi / 2 - side * math.pi / 2, 0.55))
        for k in range(4):
            g = crystal(0.55 + 0.12 * k, 0.17, 5).rotate(ry=k)
            shards.add(orient(g, unit(sn + np.array([0, 0.5 + 0.25 * k, 0.3 * (k - 1.5)])),
                              sp + np.array([0, 0.05 * k, 0.28 * (k - 1.5)])))
    out = finish("Chilly", body, 2000, union(*acc, k=0.06), 900, face, extra_accent=shards)
    return out


def bramble() -> dict:
    """Zone 11, thorn bush (grumpy): a fluffy lumpy bush covered in leaf
    clumps, soft gold thorns, leaf feet."""
    rng = rng_for("bramble")
    bush = union(sphere((0, 2.0, 0), 1.48), sphere((0.95, 1.5, 0.5), 0.95), sphere((-0.95, 1.55, 0.45), 0.95),
                 sphere((0.1, 3.05, 0.35), 0.9), sphere((-0.6, 2.75, 0.5), 0.7), k=0.35)
    bush = bush.displace(lambda P: noise3(P, 4.0, 13), 0.06)
    feet = Mesh()
    for side in (-1, 1):
        lf = leaf(1.1, 0.95, 0.3, 0.05, 6, curl=0.15)
        lf.rotate(rx=-math.pi / 2 + 0.05).rotate(ry=side * 0.35).translate(side * 0.65, 0.12, 0.2)
        feet.add(lf)
    body, face, info = make_face(bush, (0, 2.0, 0), tier=0, eye_az=0.36, eye_el=0.17, eye_r=0.5, mouth="frown",
                                 mw=0.36, mh=0.14, mouth_el=-0.2)
    leaves = leaf_cluster(bush, (0, 2.1, 0.1), rng, 26, 0.48, ymin=0.6, avoid_front=0.45)
    feet.add(leaves)
    thorns = []
    golden = math.pi * (3 - math.sqrt(5))
    for i in range(14):
        y = 1 - (i + 0.5) / 14 * 1.25
        d = _dir(i * golden + 1.3, math.asin(max(-1, min(1, y))))
        if d[2] < -0.45 and d[1] < 0.75:
            continue
        p, n = march(bush, (0, 2.1, 0.1), d)
        a = unit(d + n + np.array([0, 0.35, 0]))
        L = rng.uniform(0.6, 0.78)
        thorns.append(chain([p - a * 0.1, p + a * L * 0.5, p + a * L + np.array([0, 0.08, 0])], [0.24, 0.14, 0.04],
                            k=0.03))
    out = finish("Bramble", body, 2000, union(*thorns), 900, face, extra_body=feet)
    return out


def lilac() -> dict:
    """Zone 12, blossom tree (grumpy): a walking little tree: lumpy foliage
    head with petal clusters, a bark-grooved trunk on root legs, twig arms."""
    rng = rng_for("lilac")
    canopy = union(sphere((0, 2.85, 0), 1.45), sphere((0.95, 3.2, 0.45), 0.85), sphere((-0.95, 3.25, 0.4), 0.85),
                   sphere((0.1, 3.95, 0.35), 0.9), k=0.3).displace(lambda P: noise3(P, 4.5, 17), 0.06)
    trunk = chain([(0, 0.4, 0.05), (0, 1.2, 0.05), (0, 1.9, 0.05)], [0.6, 0.5, 0.52], k=0.1)
    limbs = [trunk.displace(ribs(9, False), 0.03)]
    for side in (-1, 1):
        limbs.append(chain([(side * 0.25, 0.85, 0.05), (side * 0.55, 0.45, -0.05), (side * 0.65, 0.2, -0.15)],
                           [0.27, 0.25, 0.23], k=0.05))
        limbs.append(foot(side * 0.68, -0.2, 0.55, -side * 0.2))
        limbs.append(chain([(side * 0.35, 1.45, 0.05), (side * 0.8, 1.7, 0.0), (side * 1.1, 2.05, -0.1),
                            (side * 1.25, 2.2, -0.2)], [0.17, 0.13, 0.09, 0.04], k=0.04))
    body = union(canopy, *limbs, k=0.12)
    body, face, info = make_face(body, (0, 2.95, 0), tier=0, eye_az=0.36, eye_el=0.08, eye_r=0.5, mouth="smirk",
                                 mw=0.36, mh=0.16, mouth_el=-0.3)
    flowers = []
    golden = math.pi * (3 - math.sqrt(5))
    n = 0
    for i in range(80):
        y = 1 - (i + 0.5) / 80 * 1.3
        d = _dir(i * golden, math.asin(max(-1, min(1, y))))
        if d[2] < -0.45 and d[1] < 0.6:
            continue
        p, nn = march(canopy, (0, 3.15, 0.1), d)
        R = frame_rot(nn)
        s = rng.uniform(0.85, 1.15)
        for k in range(5):
            a = k / 5 * TAU + rng.uniform(0, 1)
            dv = R[:, 0] * math.cos(a) + R[:, 2] * math.sin(a)
            flowers.append(ellipsoid(p + dv * 0.13 * s + nn * 0.05, (0.13 * s, 0.045, 0.09 * s),
                                     np.column_stack([dv, nn, np.cross(dv, nn)])))
        flowers.append(sphere(p + nn * 0.08, 0.05 * s))
        n += 1
        if n >= 22:
            break
    out = finish("Lilac", body, 2000, union(*flowers), 1200, face)
    return out


# --- shared pieces ----------------------------------------------------------------
def ring_loft(profile, sides: int) -> Mesh:
    """Closed ring: a closed (r, y) cross-section loop swept around +Y."""
    m = Mesh()
    n = len(profile)
    for i in range(sides):
        a = i / sides * TAU
        for r, y in profile:
            m.v.append([math.cos(a) * r, y, math.sin(a) * r])
    for i in range(sides):
        i2 = (i + 1) % sides
        for j in range(n):
            j2 = (j + 1) % n
            a, b, c, d = i * n + j, i2 * n + j, i2 * n + j2, i * n + j2
            m.f.append((a, b, c))
            m.f.append((a, c, d))
    # profile is listed counter-clockwise in (r, y): faces then point outward
    pts = np.array(m.v)
    vol = sum(np.dot(pts[a], np.cross(pts[b], pts[c])) for a, b, c in m.f)
    if vol < 0:
        m.f = [(a, c, b) for a, b, c in m.f]
    return m


def crown() -> dict:
    """Ornate gold crown for bosses: a moulded band with beaded rims, five
    bevelled points with ball tips, and five cut gems set in the band (one piece).
    Origin at its base centre; 1.6 studs across, about 1.15 tall."""
    rng = rng_for("crown")
    prof = [(0.72, 0.0), (0.8, 0.0), (0.85, 0.03), (0.86, 0.08), (0.82, 0.12), (0.82, 0.36), (0.86, 0.4),
            (0.87, 0.45), (0.83, 0.5), (0.74, 0.5), (0.72, 0.46)]
    m = ring_loft(prof, 28)
    for k in range(5):
        a = k / 5 * TAU + math.pi / 2
        dv = np.array([math.cos(a), 0, math.sin(a)])
        tv = np.array([-dv[2], 0, dv[0]])
        pts = []
        for r, th in ((0.73, 0.0), (0.85, 0.035)):
            for s in (-1, 1):
                pts.append(dv * r + tv * s * (0.3 - th) + np.array([0, 0.45, 0]))
                pts.append(dv * (r + 0.01) + tv * s * (0.12 - th * 0.5) + np.array([0, 0.75, 0]))
            pts.append(dv * (r + 0.03) + np.array([0, 1.02, 0]))
        m.add(hull(pts))
        tip = dv * 0.82 + np.array([0, 1.09, 0])
        m.add(lump(0.1, 0.1, 0.1, rng, 1, 0.0).translate(*tip))
    for k in range(5):  # big gems between the points
        a = (k + 0.5) / 5 * TAU + math.pi / 2
        dv = np.array([math.cos(a), 0, math.sin(a)])
        g = lathe([(0.0, -0.07), (0.13, 0.0), (0.1, 0.05), (0, 0.075)], 8).rotate(ry=0.2)
        m.add(orient(g, dv, dv * 0.8 + np.array([0, 0.25, 0])))
    return {"MonsterCrown": m}


def sap_blob() -> dict:
    """Glowing sap droplet heal pickup, about 1.2 studs tall, origin at its bottom."""
    m = lathe([(0, 0.0), (0.18, 0.012), (0.3, 0.05), (0.4, 0.12), (0.47, 0.22), (0.5, 0.36), (0.49, 0.48),
               (0.44, 0.62), (0.36, 0.76), (0.26, 0.9), (0.17, 1.02), (0.09, 1.12), (0, 1.2)], 20)
    return {"SapBlob": m}


def pea() -> dict:
    """Pea projectile, 0.6 studs across, origin at its centre."""
    return {"Pea": mesh(sphere((0, 0, 0), 0.3), 0.02, 240, smooth=2)}


# where MonsterCrown's base sits on each head at scale 1 (studs above the ground)
CROWN_Y = {"Wheatling": 4.3, "Prickles": 3.2, "Sniffles": 3.4, "CattailKid": 4.4, "Gemmy": 2.95, "PeaPod": 4.1,
           "Bouncy": 4.6, "Chilly": 3.3, "Bramble": 3.85, "Lilac": 4.6}

ROSTER = [  # (name, zone, builder)
    ("Wheatling", 3, wheatling), ("Prickles", 4, prickles), ("Sniffles", 5, sniffles), ("CattailKid", 6, cattail_kid),
    ("Gemmy", 7, gemmy), ("PeaPod", 8, peapod), ("Bouncy", 9, bouncy), ("Chilly", 10, chilly),
    ("Bramble", 11, bramble), ("Lilac", 12, lilac),
]


def build(name: str) -> dict:
    for n, _z, fn in ROSTER:
        if n == name:
            pieces = fn()
            ground(*pieces.values())
            return pieces
    raise KeyError(name)


def all_monsters(only=None) -> dict:
    out, info = {}, {}
    for name, zone, fn in ROSTER:
        if only and name not in only:
            continue
        pieces = fn()
        ground(*pieces.values())
        out[name] = pieces
        lo, hi = pieces[f"{name}Pupils"].bounds()
        mlo, mhi = pieces[f"{name}Mouth"].bounds()
        info[name] = {"zone": zone, "eyeY": round(float((lo[1] + hi[1]) / 2), 2), "eyeZ": round(float(lo[2]), 2),
                      "mouthY": round(float((mlo[1] + mhi[1]) / 2), 2), "mouthZ": round(float(mlo[2]), 2),
                      "crownY": CROWN_Y[name],
                      "height": round(float(max(p.bounds()[1][1] for p in pieces.values() if p.v)), 2)}
    shared = {}
    for fn in (crown, sap_blob, pea):
        shared.update(fn())
    out["Shared"] = shared
    all_monsters.info = info
    return out
