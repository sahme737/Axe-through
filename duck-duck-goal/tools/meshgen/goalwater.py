"""Goal whirlpool shells (Config.Goal.Whirlpool, client GoalWater controller).

Goal space like the other Goal* pieces: origin = centre of the funnel mouth (Geo.goalFrame), -Z points
INTO the funnel, X = RightVector, Y = UpVector. The shells line the game's COLLISION funnel: a straight
cone from MOUTH_R at the mouth plane to THROAT_R at DEPTH (Config.Goal.MouthRadius / ThroatRadius /
Depth). Keep these three numbers equal to Config.Goal.

Every shell is a thin closed solid (check.py wants closed pieces): the face you see looks toward the
funnel axis, and a plain cone strip closes the back (it faces the funnel skin, so it is culled from
inside the funnel). All of them are bodies of revolution about the Z axis apart from the body's swell
relief, and their bounds are centred on the axis, so a spin about the axis is clean.

UVs are PLANAR, looking down the funnel axis: uv = skin point (x, y) / (2 * R_UV) + 0.5, taken on the
funnel skin at the vertex's depth (not at the inset vertex), so every layer shares one mapping and each
texture is simply a picture of the spiral (tools/blender/goal/game_textures.py draws them).
"""
from __future__ import annotations

import math

import numpy as np

from uvmesh import UVMesh

MOUTH_R, THROAT_R, DEPTH = 17.0, 7.5, 16.0  # = Config.Goal.MouthRadius, ThroatRadius, Depth
R_UV = 17.5  # the textures span [-R_UV, R_UV] in X and Y
SLOPE = (MOUTH_R - THROAT_R) / DEPTH  # radius lost per stud of depth
NORM = math.sqrt(1 + SLOPE * SLOPE)

# layer placement (studs inside the collision cone, along its normal) and depth ranges
BODY_INSET, BODY_SWELL = 0.08, 0.16  # the ball sinks at most BODY_INSET + BODY_SWELL = 0.24 into the water
BODY_D0, BODY_D1 = 0.45, 15.9  # the top edge sits inside the rim tube, the bottom just before the back cap
SWELL_ARMS, SWELL_TURNS, SWELL_BEND = 5, 1.25, 0.7  # the same spiral law as the body texture
FOAM_INSET, FOAM_D0, FOAM_D1 = 0.34, 0.9, 15.7
LIP_INSET, LIP_D0, LIP_D1 = 0.44, 0.8, 6.6
THROAT_D, THROAT_DISH, THROAT_BACK = 15.55, 0.30, 0.42  # rim depth, how far the centre dishes back, back cone
THROAT_R_FIT = 0.985  # disc radius as a share of the body's radius at THROAT_D
THROAT_UV = 1.02  # the throat texture spans [-1.02, 1.02] disc radii


def skin_r(d: float) -> float:
    return MOUTH_R - SLOPE * min(max(d, 0.0), DEPTH)


def twist(q: float, turns: float = SWELL_TURNS, bend: float = SWELL_BEND) -> float:
    q = min(max(q, 0.0), 1.05)
    return 2 * math.pi * turns * (q + bend * q * q) / (1 + bend)


def swell(theta: float, d: float) -> float:
    """0..1 height of the body's spiral swells at this angle and depth."""
    return 0.5 + 0.5 * math.cos(SWELL_ARMS * theta + twist(d / DEPTH))


def _point(theta: float, d: float, inset: float):
    r = skin_r(d) - inset / NORM
    z = -d + inset * SLOPE / NORM
    return (r * math.cos(theta), r * math.sin(theta), z)


def _uv(theta: float, d: float):
    r = skin_r(d)
    return (r * math.cos(theta) / (2 * R_UV) + 0.5, r * math.sin(theta) / (2 * R_UV) + 0.5)


def _finish(v, f, uv) -> UVMesh:
    m = UVMesh(np.array(v, float), np.array(f, int), None, np.array(uv, float))
    if m.volume() < 0:
        m = m.flip()
    m.n = None
    m.with_normals()
    return m


def shell(inset: float, d0: float, d1: float, seg: int, rings: int, lift: float = 0.03, relief=None) -> UVMesh:
    """A lining shell from depth d0 to d1. The two boundary rings sit at `inset`; the rings between sit
    `lift` further in (plus `relief(theta, d)` studs), and a plain cone strip between the boundary rings
    closes the back."""
    v, uv, f = [], [], []
    for a in range(rings + 1):
        d = d0 + (d1 - d0) * a / rings
        edge = a == 0 or a == rings
        # the relief fades in over the first 8% and out over the last 5% of the shell
        t = a / rings
        fade = min(1.0, t / 0.08) * min(1.0, (1 - t) / 0.05)
        for j in range(seg):
            th = 2 * math.pi * j / seg
            extra = 0.0 if edge else lift + (relief(th, d) * fade if relief else 0.0)
            v.append(_point(th, d, inset + extra))
            uv.append(_uv(th, d))
    for a in range(rings):
        for j in range(seg):
            j2 = (j + 1) % seg
            p, q, r, s = a * seg + j, a * seg + j2, (a + 1) * seg + j2, (a + 1) * seg + j
            f += [(p, q, r), (p, r, s)]
    # back strip: its own copies of the two boundary rings (sharp edge: separate normals)
    base = len(v)
    for d in (d0, d1):
        for j in range(seg):
            th = 2 * math.pi * j / seg
            v.append(_point(th, d, inset))
            uv.append(_uv(th, d))
    for j in range(seg):
        j2 = (j + 1) % seg
        p, q, r, s = base + j, base + j2, base + seg + j2, base + seg + j
        f += [(p, r, q), (p, s, r)]
    return _finish(v, f, uv)


def body(seg: int = 64, rings: int = 18) -> UVMesh:
    return shell(BODY_INSET, BODY_D0, BODY_D1, seg, rings, lift=0.02, relief=lambda th, d: BODY_SWELL * swell(th, d))


def foam_arms(seg: int = 64, rings: int = 4) -> UVMesh:
    return shell(FOAM_INSET, FOAM_D0, FOAM_D1, seg, rings)


def lip_foam(seg: int = 64, rings: int = 3) -> UVMesh:
    return shell(LIP_INSET, LIP_D0, LIP_D1, seg, rings)


def throat_radius() -> float:
    return (skin_r(THROAT_D) - BODY_INSET / NORM) * THROAT_R_FIT


def throat(seg: int = 48, rings: int = 4) -> UVMesh:
    """Shallow dish across the throat, facing the mouth (+Z). Own planar UV: +-THROAT_UV radii."""
    R = throat_radius()
    v, uv, f = [], [], []

    def add(rho, th, depth):
        x, y = R * rho * math.cos(th), R * rho * math.sin(th)
        v.append((x, y, -depth))
        uv.append((x / (2 * R * THROAT_UV) + 0.5, y / (2 * R * THROAT_UV) + 0.5))
        return len(v) - 1

    front = []
    for a in range(rings):
        rho = 1 - a / rings
        front.append([add(rho, 2 * math.pi * j / seg, THROAT_D + THROAT_DISH * (1 - rho)) for j in range(seg)])
    centre = add(0.0, 0.0, THROAT_D + THROAT_DISH)
    for a in range(rings - 1):
        for j in range(seg):
            j2 = (j + 1) % seg
            p, q, r, s = front[a][j], front[a][j2], front[a + 1][j2], front[a + 1][j]
            f += [(p, q, r), (p, r, s)]
    for j in range(seg):
        f.append((front[-1][j], front[-1][(j + 1) % seg], centre))
    back = [add(1.0, 2 * math.pi * j / seg, THROAT_D) for j in range(seg)]
    bc = add(0.0, 0.0, THROAT_D + THROAT_BACK)
    for j in range(seg):
        f.append((back[(j + 1) % seg], back[j], bc))
    return _finish(v, f, uv)


def goal_water() -> dict:
    return {"GoalWaterBody": body(), "GoalFoamArms": foam_arms(), "GoalLipFoam": lip_foam(), "GoalThroat": throat()}
