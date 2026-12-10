"""Duck Duck Goal models. Every function returns {piece name: Mesh}.

Spaces (studs, +Y up):
- duck space: origin = the duck's collision sphere centre (radius 1.6), duck faces -Z.
  Hats are already placed on the head in duck space.
- ball space: origin = ball centre, poles on Y (like BallModel's caps).
- goal space: origin = centre of the funnel mouth (Geo.goalFrame), -Z (LookVector) points
  INTO the funnel, X = RightVector, Y = UpVector.
- stadium props: origin = the box centre, the lit / decorated face looks along -Z.
- crowd duck: origin = centre of the old 1.7 x 2.1 x 1.7 fan sphere, faces -Z.
"""
from __future__ import annotations

import math

import numpy as np

from smooth import (Mesh, refine, Rx, Ry, Rz, T, chaikin, circle_profile, flipped_faces, frame, geodesic,
                    lathe, merge, norm, rounded_box, ring_path, round_rect_profile, scaled,
                    sd_capsule, sd_ellipsoid, sd_round_cone, sd_sphere, shrinkwrap, smax, smin,
                    sweep, uv_sphere)

R3 = lambda m: m[:3, :3]  # noqa: E731

HEAD_C = np.array([0.0, 1.55, -0.9])
HEAD_R = 1.0


def wrap(sdf, centre, freq, reach=4.0, relax=20, stretch=None, rot=None, refine_tol=0.0) -> Mesh:
    """Shrinkwrap a geodesic sphere onto an SDF. stretch/rot squash the ray
    directions like the target shape (more rays toward long ends). Relaxation
    is backed off until no triangle flips."""
    base = geodesic(freq)
    if stretch is not None:
        R = np.eye(3) if rot is None else np.asarray(rot, float)
        base = Mesh(base.v * np.asarray(stretch, float) @ R.T, base.f, None)
    for r in sorted({relax, relax // 2, relax // 4, 0}, reverse=True):
        m = shrinkwrap(sdf, centre, base, reach=reach, relax=r)
        if refine_tol:
            m = refine(m, sdf, refine_tol)
        if not flipped_faces(m):
            return m
    raise ValueError("shrinkwrap produced flipped faces")


# --------------------------------------------------------------------------
# Duck
# --------------------------------------------------------------------------
def duck_body_sdf():
    main = sd_ellipsoid((0, -0.1, 0.1), (1.45, 0.98, 1.8))
    chest = sd_ellipsoid((0, 0.12, -0.72), (1.25, 1.05, 1.12))
    # raised, pointed tail, pinched slightly flat side to side
    tail = scaled(sd_round_cone((0, 0.2, 0.9), (0, 1.38, 1.95), 0.84, 0.2), (0, 0.6, 1.5), (0.85, 1, 1))
    neck = sd_capsule((0, 0.55, -0.68), (0, 1.3, -0.86), 0.72)
    head = sd_ellipsoid(HEAD_C, (1.02, 0.98, 1.0))
    body = smin(0.6, main, chest)
    body = smin(0.55, body, tail)
    body = smin(0.5, body, neck)
    return smin(0.35, body, head)


def duck_wing_sdf(s: int):
    c = np.array([s * 1.2, 0.2, 0.35])
    rot = R3(Rz(s * math.radians(12)) @ Rx(math.radians(-16)))
    main = sd_ellipsoid(c, (0.26, 0.62, 0.98), rot)
    tip = sd_round_cone(c + np.array([0, 0.1, 0.4]), c + np.array([-s * 0.14, 0.58, 1.1]), 0.3, 0.08)
    return smin(0.3, main, tip), c + np.array([0, 0.1, 0.2]), rot


# eye placement and size (a cartoon rubber duck: eyes close together on the front of the face)
EYE = {"x": 0.33, "y": 0.36, "white": (0.32, 0.4, 0.17), "px": 0.28, "py": 0.33, "pupil": (0.17, 0.21, 0.08)}


def eye_dir(s: int) -> np.ndarray:
    return norm((s * EYE["x"], EYE["y"], -0.8))


def duck() -> dict:
    out = {}
    out["DuckBody"] = wrap(duck_body_sdf(), (0, 0.5, -0.2), 9, relax=3, stretch=(1.2, 1.15, 1.45), refine_tol=0.009)
    wings = []
    for s in (-1, 1):
        sdf, c, rot = duck_wing_sdf(s)
        wings.append(wrap(sdf, c, 4, reach=2.5, relax=4, stretch=(0.3, 0.7, 1.1), rot=rot, refine_tol=0.015))
    out["DuckWings"] = merge(*wings)
    upper = sd_ellipsoid((0, 1.3, -1.9), (0.6, 0.24, 0.56), R3(Rx(math.radians(-8))))
    lower = sd_ellipsoid((0, 1.1, -1.82), (0.48, 0.15, 0.45))
    out["DuckBeak"] = wrap(smin(0.07, upper, lower), (0, 1.22, -1.9), 5, reach=2, stretch=(1.1, 0.4, 1), refine_tol=0.01)

    whites, pupils, shines = [], [], []
    for s in (-1, 1):
        n = eye_dir(s)
        c = HEAD_C + n * 0.97
        whites.append(wrap(sd_ellipsoid(c, EYE["white"], frame(n)), c, 5, reach=1, refine_tol=0.004))
        npup = norm((s * EYE["px"], EYE["py"], -0.86))
        pc = HEAD_C + npup * (0.97 + EYE["white"][2] * 0.83)
        pupils.append(wrap(sd_ellipsoid(pc, EYE["pupil"], frame(npup)), pc, 4, reach=0.6, refine_tol=0.004))
        sc = pc + npup * 0.06 + np.array([-0.045, 0.06, 0])
        shines.append(wrap(sd_sphere(sc, 0.045), sc, 1, reach=0.2, relax=0))
    out["DuckEyeWhites"] = merge(*whites)
    out["DuckPupils"] = merge(*pupils)
    out["DuckEyeShine"] = merge(*shines)
    return out


# --------------------------------------------------------------------------
# Hats (duck space)
# --------------------------------------------------------------------------
def hat_mohawk() -> Mesh:
    spikes = []
    angles = [48, 22, -4, -30, -56]
    lengths = [0.72, 0.95, 1.05, 0.95, 0.72]
    for a, L in zip(angles, lengths):
        ar = math.radians(a)
        d = np.array([0, math.cos(ar), -math.sin(ar)])
        sweep_back = math.radians(a - 18)
        ax = np.array([0, math.cos(sweep_back), -math.sin(sweep_back)])
        b = HEAD_C + d * 0.86
        tip = b + ax * L
        cone = sd_round_cone(b, tip, 0.3, 0.1)
        sdf = scaled(cone, b, (0.75, 1, 1))
        F = frame(np.cross(ax, (1, 0, 0)), ax)  # columns: right(x), up(ax), fwd
        spikes.append(wrap(sdf, b + ax * L * 0.4, 3, reach=2, stretch=(0.15, L * 0.6, 0.3), rot=F, refine_tol=0.012))
    return merge(*spikes)


def hat_goggles() -> dict:
    yb = 1.84
    rr = math.sqrt(HEAD_R ** 2 - (yb - HEAD_C[1]) ** 2) + 0.035
    path, u, v = ring_path(rr, 48, centre=(HEAD_C[0], yb, HEAD_C[2]))
    band = sweep(path, u, v, round_rect_profile(0.09, 0.27, 0.04, 2))
    parts = [band]
    lenses = []
    for s in (-1, 1):
        n = eye_dir(s)
        F = frame(n)
        right, up = F[:, 0], F[:, 1]
        c = HEAD_C + n * 1.06
        rot = np.stack([right, n, -up], axis=1)
        p, uu, vv = ring_path((0.37, 0.32), 32, centre=c, axis_rot=rot)
        parts.append(sweep(p, uu, vv, circle_profile(0.075, 0.075, 8)))
        lc = HEAD_C + n * 1.07
        lenses.append(wrap(sd_ellipsoid(lc, (0.34, 0.29, 0.12), F), lc, 4, reach=1))
    bridge = sd_capsule((-0.2, 1.93, -1.93), (0.2, 1.93, -1.93), 0.06)
    parts.append(wrap(bridge, (0, 1.93, -1.93), 3, reach=0.5, stretch=(0.26, 0.06, 0.06)))
    return {"HatGogglesStrap": merge(*parts), "HatGogglesLenses": merge(*lenses)}


PIRATE_A = 1.05  # distance from the hat axis to the middle of each brim side
PIRATE_RC = 0.72  # crown radius
PIRATE_XF = T(0, 2.18, -0.85) @ Rx(math.radians(10)) @ np.diag([1.15, 1.15, 1.15, 1.0])  # hat local -> duck space


def _pirate_R(th: float) -> float:
    sides = [math.radians(-90), math.radians(30), math.radians(150)]
    acc = sum(max(math.cos(th - s), 0.0) ** 2 for s in sides)
    return PIRATE_A / math.sqrt(acc)


def _pirate_H(th: float) -> float:
    R = _pirate_R(th)
    c = ((PIRATE_A / R) - 0.7071) / (1 - 0.7071)
    c = min(max(c, 0.0), 1.0)
    front = max(math.cos(th + math.pi / 2), 0.0) ** 6
    return 0.24 + 0.48 * c ** 1.5 + 0.12 * front


def hat_pirate() -> dict:
    rc = PIRATE_RC

    def profile(th):
        R, H = _pirate_R(th), _pirate_H(th)
        w0 = min(0.25, H * 0.5)
        pts = [(0, 0), (0.5 * R, 0.0), (0.85 * R, 0.02), (0.97 * R, 0.1), (R, w0), (R + 0.02, H),
               (R - 0.035, H + 0.055), (R - 0.09, H - 0.01), (R - 0.1, w0 + 0.02), (R - 0.17, 0.14),
               (rc + 0.15, 0.11), (rc, 0.2), (rc, 0.48), (rc * 0.97, 0.76), (rc * 0.85, 0.96),
               (rc * 0.5, 1.05), (0, 1.07)]
        return chaikin(pts, 1)

    hat = lathe(profile, 40).transform(PIRATE_XF)

    # skull and crossbones on the front wall, in hat-local space
    zc = -(PIRATE_A + 0.05)
    c = np.array([0, 0.5, zc])
    skull = smin(0.06, sd_ellipsoid(c, (0.16, 0.14, 0.065)), sd_ellipsoid(c + [0, -0.12, 0.01], (0.1, 0.07, 0.05)))
    for s in (-1, 1):
        skull = smax(0.05, skull, sd_sphere(c + [s * 0.065, 0.0, -0.085], 0.05))
    pieces = [wrap(skull, c, 4, reach=0.6)]
    bc = c + np.array([0, -0.03, 0.025])
    for s in (-1, 1):
        a = bc + np.array([-0.25 * s, -0.19, 0])
        b = bc + np.array([0.25 * s, 0.13, 0])
        bone = sd_capsule(a, b, 0.032)
        for e in (a, b):
            for o in (-1, 1):
                k = e + np.array([0.04 * o * s, -0.04 * o, 0]) * 0.8
                bone = smin(0.03, bone, sd_sphere(k, 0.045))
        axb = norm(b - a)
        F = frame(np.cross(axb, (0, 0, 1)), axb)
        pieces.append(wrap(bone, bc + np.array([0.012 * s, 0.008, 0.004 * s]), 4, reach=0.6, relax=20,
                           stretch=(0.06, 0.3, 0.06), rot=F))
    skull_mesh = merge(*pieces).transform(PIRATE_XF)
    return {"HatPirate": hat, "HatPirateSkull": skull_mesh}


def hats() -> dict:
    out = {"HatMohawk": hat_mohawk()}
    out.update(hat_goggles())
    out.update(hat_pirate())
    return out


# --------------------------------------------------------------------------
# Beach ball
# --------------------------------------------------------------------------
BALL_R = 5.5
GORES = 6


def ball_gore(k: int, lon=8, lat=32, R=BALL_R) -> Mesh:
    """Solid orange-segment wedge: the outer lune (analytic smooth normals)
    plus two flat walls meeting on the Y axis, so each gore is closed."""
    p0 = 2 * math.pi * k / GORES
    p1 = 2 * math.pi * (k + 1) / GORES
    pm = (p0 + p1) / 2

    def sph(th, ph):
        return np.array([math.sin(th) * math.cos(ph), math.cos(th), math.sin(th) * math.sin(ph)])

    v, n, f = [], [], []
    v.append(sph(0, 0) * R)
    n.append(sph(0, 0))
    ring = {}
    for i in range(1, lat):
        th = math.pi * i / lat
        for j in range(lon + 1):
            ph = p0 + (p1 - p0) * j / lon
            ring[i, j] = len(v)
            d = sph(th, ph)
            v.append(d * R)
            n.append(d)
    S = len(v)
    v.append(sph(math.pi, 0) * R)
    n.append(sph(math.pi, 0))
    for j in range(lon):
        f.append((0, ring[1, j], ring[1, j + 1]))
        f.append((S, ring[lat - 1, j], ring[lat - 1, j + 1]))
    for i in range(1, lat - 1):
        for j in range(lon):
            a, b, c, d = ring[i, j], ring[i, j + 1], ring[i + 1, j], ring[i + 1, j + 1]
            f += [(a, c, d), (a, d, b)]
    # walls: separate vertices with flat normals
    for ph, sgn in ((p0, -1), (p1, 1)):
        wn = np.array([-math.sin(ph), 0, math.cos(ph)]) * sgn
        arc = [sph(math.pi * i / lat, ph) * R for i in range(lat + 1)]
        o = len(v)
        v.append(sph(math.pi / 2, pm) * R * 0.01)  # own axis point, so merged gores stay manifold
        n.append(wn)
        for p in arc:
            v.append(p)
            n.append(wn)
        for i in range(lat):
            f.append((o, o + 1 + i, o + 2 + i))
    v = np.array(v)
    f = np.array(f, int)
    inside = sph(math.pi / 2, pm) * R * 0.5
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    flip = np.einsum("ij,ij->i", fn, v[f].mean(axis=1) - inside) < 0
    f[flip] = f[flip][:, ::-1]
    return Mesh(v, f, np.array(n))


def ball_cap(sign: int, R=BALL_R) -> Mesh:
    thc = math.radians(13)
    ro, ri = R * 1.012, R * 0.985

    def profile(th):
        pts = [(0, ri)]
        for t in (0.5, 1.0):
            a = thc * t
            pts.append((ri * math.sin(a), ri * math.cos(a)))
        e = thc + math.radians(0.6)
        rm = (ro + ri) / 2
        pts.append((rm * math.sin(e), rm * math.cos(e)))
        for t in (1.0, 0.8, 0.6, 0.4, 0.2):
            a = thc * t
            pts.append((ro * math.sin(a), ro * math.cos(a)))
        pts.append((0, ro))
        return pts

    m = lathe(profile, 32)
    if sign < 0:
        m = m.transform(Rx(math.pi))
    return m


def ball() -> dict:
    g = [ball_gore(k) for k in range(GORES)]
    return {
        "BallPanelA": g[0],
        "BallPanelB": g[2],
        "BallPanelC": g[4],
        "BallPanelWhite": merge(g[1], g[3], g[5]),
        "BallCap": merge(ball_cap(1), ball_cap(-1)),
    }


# --------------------------------------------------------------------------
# Funnel goal (goal space)
# --------------------------------------------------------------------------
MOUTH_R, THROAT_R, DEPTH = 14.0, 6.5, 16.0
TO_GOAL = np.array([[1, 0, 0, 0], [0, 0, 1, 0], [0, -1, 0, 0], [0, 0, 0, 1]], float)  # lathe +Y -> goal -Z


def goal_r(d: float) -> float:
    f = min(max(d / DEPTH, 0.0), 1.0)
    return MOUTH_R + (THROAT_R - MOUTH_R) * f


def rounded_polygon(pts, radii, k=3, closed=True):
    """Replace each corner with a quadratic-Bezier fillet of k+1 points."""
    pts = np.asarray(pts, float)
    out = []
    n = len(pts)
    for i in range(n):
        P = pts[i]
        r = radii[i] if hasattr(radii, "__len__") else radii
        if r <= 0 or (not closed and (i == 0 or i == n - 1)):
            out.append(P)
            continue
        A, B = pts[i - 1], pts[(i + 1) % n]
        ua, ub = (A - P) / np.linalg.norm(A - P), (B - P) / np.linalg.norm(B - P)
        t = min(r, np.linalg.norm(A - P) * 0.45, np.linalg.norm(B - P) * 0.45)
        a, b = P + ua * t, P + ub * t
        for s in np.linspace(0, 1, k + 1):
            out.append((1 - s) ** 2 * a + 2 * (1 - s) * s * P + s * s * b)
    return np.array(out)


def lathe_loop(profile, seg) -> Mesh:
    """Revolve a closed (rho, y) loop about +Y (torus topology)."""
    path, u, v = ring_path(1.0, seg)
    # each ring point = rho * radial + y * up; build directly
    th = np.linspace(0, 2 * math.pi, seg, endpoint=False)
    radial = np.stack([np.cos(th), np.zeros(seg), np.sin(th)], axis=1)
    zero = np.zeros((seg, 3))
    return sweep(zero, radial, np.tile([0, 1.0, 0], (seg, 1)), profile)


def goal() -> dict:
    seg = 96
    d_end = DEPTH + 0.3

    def r_out(d):
        return goal_r(d) + 1.0 + 0.8 * (1 - min(d, DEPTH) / DEPTH) ** 2

    outer = [(r_out(d), d) for d in np.linspace(d_end, 0, 6)]
    shell_poly = [(goal_r(0), 0), (goal_r(d_end), d_end)] + outer
    shell = lathe_loop(rounded_polygon(shell_poly, [0.4, 0.4, 0.4, 0, 0, 0, 0, 0.4], 3), seg)

    inner_poly = [(goal_r(0) - 0.27, 0.0), (goal_r(DEPTH) - 0.27, DEPTH),
                  (goal_r(DEPTH) - 0.15, DEPTH), (goal_r(0) - 0.15, 0.0)]
    inner = lathe_loop(rounded_polygon(inner_poly, 0.04, 2), seg)

    rings = []
    for d in np.linspace(1.9, 15.0, 8):
        path, u, v = ring_path(goal_r(d) - 0.27, 64, centre=(0, d, 0))
        rings.append(sweep(path, u, v, circle_profile(0.11, 0.11, 6)))

    path, u, v = ring_path(MOUTH_R + 0.6, seg, centre=(0, 0, 0))
    rim = sweep(path, u, v, circle_profile(1.25, 1.1, 16))

    back_poly = [(0, DEPTH + 0.05), (6.6, DEPTH), (7.1, DEPTH + 0.6), (6.6, DEPTH + 1.2), (0, DEPTH + 1.3)]
    bp = rounded_polygon(back_poly, [0, 0.35, 0.35, 0.35, 0], 3, closed=False)
    back = lathe(lambda th: bp, 64)

    return {k: m.transform(TO_GOAL) for k, m in {
        "GoalShell": shell, "GoalRim": rim, "GoalInner": inner,
        "GoalRings": merge(*rings), "GoalBack": back}.items()}


# --------------------------------------------------------------------------
# Stadium dressing
# --------------------------------------------------------------------------
def chevron_panel() -> dict:
    panel = rounded_box((4.0, 2.25, 0.15), 0.12, m=2)
    arms = []
    L, W, Tk = 2.3, 0.6, 0.15
    for xa in (-1.5, 0.7, 2.9):
        for s in (1, -1):
            box = rounded_box((L / 2, W / 2, Tk), 0.1, m=1)
            # long axis points from the outer end toward the apex at (xa, 0)
            m = T(xa - 0.62, s * 0.62, -0.2) @ Rz(-s * math.pi / 4)
            arms.append(box.transform(m))
    return {"ChevronPanel": panel, "ChevronArrows": merge(*arms)}


def floodlight() -> dict:
    housing = rounded_box((8.0, 4.5, 0.8), 0.35, m=2).translate(0, 0, 0.2)
    back = rounded_box((6.0, 3.2, 0.6), 0.3, m=1).translate(0, 0, 1.3)
    lamps = []
    for i in range(5):
        for j in range(3):
            lamps.append(rounded_box((1.25, 1.15, 0.25), 0.18, m=1).translate(-6.0 + 3.0 * i, -2.8 + 2.8 * j, -0.6))
    return {"FloodlightHead": merge(housing, back), "FloodlightLamps": merge(*lamps)}


def _ellipsoid(lon, lat, c, r, rx=0.0) -> Mesh:
    """Low-poly UV ellipsoid with analytic smooth normals."""
    u = uv_sphere(lon, lat)
    r = np.asarray(r, float)
    n = u.v / r
    n /= np.linalg.norm(n, axis=1, keepdims=True)
    return Mesh(u.v * r, u.f, n).transform(T(*c) @ Rx(rx))


def crowd_duck() -> Mesh:
    """80 triangles: body, head and beak, three overlapping closed shells.
    Seen from far away in the stands, so silhouette and smooth shading only."""
    body = _ellipsoid(8, 4, (0, -0.48, 0.1), (0.8, 0.56, 0.86), rx=math.radians(-12))
    head = _ellipsoid(6, 3, (0, 0.4, -0.15), (0.47, 0.5, 0.47))
    beak = _ellipsoid(4, 2, (0, 0.32, -0.6), (0.2, 0.08, 0.2))
    return merge(body, head, beak)


def stadium() -> dict:
    out = {}
    out.update(chevron_panel())
    out.update(floodlight())
    out["CrowdDuck"] = crowd_duck()
    return out


def all_models() -> dict:
    return {"Duck": duck(), "Hats": hats(), "Ball": ball(), "Goal": goal(), "Stadium": stadium()}
