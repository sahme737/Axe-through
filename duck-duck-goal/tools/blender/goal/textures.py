"""Generate the alpha textures for the goal whirlpool shells (the same PNGs would be uploaded to Roblox
as SurfaceAppearance ColorMaps). All shells use a PLANAR UV looking down the funnel axis, so each
texture is literally a picture of a spiral: no seam, and spinning the mesh spins the picture.

usage: python3 textures.py <outdir> [orange|blue]
"""
import math
import os
import sys

import numpy as np
from PIL import Image
from scipy.spatial import cKDTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import FLARE, PALETTES, R_DISC, R_MOUTH, R_THROAT, R_UV  # noqa: E402

SIZE = 1024
TAU = 2 * math.pi


# ---------------------------------------------------------------- noise helpers
def pnoise(seed: int, beta: float = 2.0, n: int = 512) -> np.ndarray:
    """Periodic fractal noise, values uniform in 0..1."""
    rng = np.random.default_rng(seed)
    f = np.fft.fft2(rng.standard_normal((n, n)))
    fy = np.fft.fftfreq(n)[:, None]
    fx = np.fft.fftfreq(n)[None, :]
    k = np.sqrt(fx * fx + fy * fy)
    k[0, 0] = 1
    f = f / k ** (beta / 2)
    f[0, 0] = 0
    x = np.real(np.fft.ifft2(f))
    order = x.ravel().argsort().argsort().reshape(x.shape)
    return order / (n * n - 1.0)


def pworley(seed: int, points: int = 140, n: int = 512):
    """Periodic cellular noise: returns (F1, F2 - F1), both roughly 0..1."""
    rng = np.random.default_rng(seed)
    p = rng.random((points, 2))
    tiles = np.concatenate([p + (i, j) for i in (-1, 0, 1) for j in (-1, 0, 1)])
    tree = cKDTree(tiles)
    g = (np.arange(n) + 0.5) / n
    gx, gy = np.meshgrid(g, g)
    d, _ = tree.query(np.stack([gx.ravel(), gy.ravel()], 1), k=2)
    scale = math.sqrt(points)
    f1 = (d[:, 0] * scale).reshape(n, n)
    f21 = ((d[:, 1] - d[:, 0]) * scale).reshape(n, n)
    return f1, f21


def sample(p: np.ndarray, u: np.ndarray, v: np.ndarray) -> np.ndarray:
    """Bilinear lookup with wrap; u, v in periods."""
    n = p.shape[0]
    x = (u % 1.0) * n
    y = (v % 1.0) * n
    x0 = np.floor(x).astype(int) % n
    y0 = np.floor(y).astype(int) % n
    x1 = (x0 + 1) % n
    y1 = (y0 + 1) % n
    fx = x - np.floor(x)
    fy = y - np.floor(y)
    return (p[y0, x0] * (1 - fx) + p[y0, x1] * fx) * (1 - fy) + (p[y1, x0] * (1 - fx) + p[y1, x1] * fx) * fy


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def lerp3(c0, c1, t):
    t = t[..., None]
    return np.asarray(c0)[None, None, :] * (1 - t) + np.asarray(c1)[None, None, :] * t


def mixc(a, b, t):
    t = t[..., None]
    return a * (1 - t) + b * t


def save(path, rgb, alpha=None):
    rgb = np.clip(rgb, 0, 1) ** (1 / 2.2)  # linear -> sRGB
    if alpha is None:
        img = Image.fromarray((rgb * 255 + 0.5).astype(np.uint8), "RGB")
    else:
        a = np.clip(alpha, 0, 1)[..., None]
        img = Image.fromarray((np.concatenate([rgb, a], 2) * 255 + 0.5).astype(np.uint8), "RGBA")
    img.save(path)


def save_gray(path, h):
    Image.fromarray((np.clip(h, 0, 1) * 255 + 0.5).astype(np.uint8), "L").save(path)


# ---------------------------------------------------------------- funnel coordinates
def funnel_coords(r_uv=R_UV):
    g = ((np.arange(SIZE) + 0.5) / SIZE * 2 - 1) * r_uv
    x, y = np.meshgrid(g, -g)  # image row 0 = +y (v = 1)
    r = np.sqrt(x * x + y * y)
    th = np.arctan2(y, x)
    rr = np.clip((r - R_THROAT) / (R_MOUTH - R_THROAT), 0, None)
    q = 1 - rr ** (1 / FLARE)  # 0 at the mouth, 1 at the throat (negative outside the mouth)
    return r, th, q


def twist(q, turns, bend=0.7):
    qc = np.clip(q, 0, 1.05)
    return TAU * turns * (qc + bend * qc * qc) / (1 + bend)


def lip_fade(q, a=0.035, b=0.085):
    """0 right under the lip, 1 a little further in; and 0 outside the mouth."""
    return smooth(a, b, q)


# ---------------------------------------------------------------- textures
def tex_inner(pal):
    """Opaque inner skin: lighter goal colour at the lip, deep in the middle, dark at the throat."""
    _, _, q = funnel_coords()
    qc = np.clip(q, 0, 1)
    c = lerp3(pal["inner_light"], pal["inner_deep"], smooth(0.0, 0.6, qc))
    c = mixc(c, lerp3(pal["inner_dark"], pal["inner_dark"], qc), smooth(0.55, 1.0, qc) * 0.9)
    return c, None


def tex_a_glaze(pal):
    """A: thin translucent water glaze with two broad soft arms + baked glitter specks."""
    r, th, q = funnel_coords()
    n1 = pnoise(11, 2.4)
    n2 = pnoise(12, 1.6)
    a = 2 * th + twist(q, 0.9)
    warp = (sample(n1, th / TAU * 2, q * 1.2) - 0.5) * 2.2
    h = 0.5 + 0.5 * np.cos(a + warp)
    streak = sample(n2, a / TAU * 5, q * 1.6)
    body = np.clip(h ** 1.4 * 0.75 + 0.35 * (streak - 0.4), 0, 1)
    col = lerp3(pal["water_mid"], pal["water_light"], np.clip(body * 1.3, 0, 1))
    col = mixc(col, lerp3(pal["foam"], pal["foam"], body), smooth(0.75, 1.0, body) * 0.6)
    alpha = (0.06 + 0.42 * body) * lip_fade(q) * (1 - 0.5 * smooth(0.8, 1.0, q))
    # glitter specks (white, opaque), denser toward the throat like the trailer
    rng = np.random.default_rng(5)
    spark = np.zeros_like(r)
    yy, xx = np.mgrid[0:SIZE, 0:SIZE]
    count = 0
    while count < 900:
        px, py = rng.random(2) * SIZE
        rx = (px + 0.5) / SIZE * 2 - 1
        ry = (py + 0.5) / SIZE * 2 - 1
        rad = math.hypot(rx, ry) * R_UV
        if rad < R_THROAT + 0.2 or rad > R_MOUTH - 1.2:
            continue
        if rng.random() > 0.35 + 0.65 * (1 - (rad - R_THROAT) / (R_MOUTH - R_THROAT)):
            continue
        s = rng.uniform(1.6, 4.2)
        x0, x1 = int(max(px - 3 * s, 0)), int(min(px + 3 * s + 1, SIZE))
        y0, y1 = int(max(py - 3 * s, 0)), int(min(py + 3 * s + 1, SIZE))
        d2 = (xx[y0:y1, x0:x1] - px) ** 2 + (yy[y0:y1, x0:x1] - py) ** 2
        spark[y0:y1, x0:x1] = np.maximum(spark[y0:y1, x0:x1], np.exp(-d2 / (s * s)))
        count += 1
    spark = smooth(0.25, 0.7, spark)
    col = mixc(col, lerp3(pal["foam"], pal["foam"], spark), spark)
    alpha = np.maximum(alpha, spark)
    return col, alpha


def tex_a_rings(pal):
    """A: a 3-start tight foam spiral = rings that travel toward the throat as the shell spins."""
    r, th, q = funnel_coords()
    n1 = pnoise(21, 2.2)
    n2 = pnoise(22, 1.2)
    f1, f21 = pworley(23, 260)
    turns = 6.0
    a = 3 * th + TAU * turns * np.clip(q, 0, 1.05) ** 0.9
    warp = (sample(n1, th / TAU * 3, q * 2) - 0.5) * 0.9
    c = np.cos(a + warp)
    edge = sample(n2, th / TAU * 14, q * 7)
    thick = 0.60 - 0.18 * smooth(0.0, 0.8, q)  # rings a little thicker at the lip
    d = c - thick + (edge - 0.5) * 0.55
    core = smooth(-0.06, 0.10, d)
    # lacy holes in the foam edge, solid core
    holes = smooth(0.25, 0.6, sample(f1, th / TAU * 16, q * 9))
    lace = core * (1 - 0.7 * holes * (1 - smooth(0.1, 0.45, d)))
    # spray beads beside each ring
    bead = smooth(0.80, 0.95, sample(n2, th / TAU * 40 + 0.3, q * 24)) * smooth(-0.55, -0.1, d) * (1 - core)
    alpha = np.clip(lace + 0.9 * bead, 0, 1) * lip_fade(q, 0.05, 0.14) * (1 - smooth(0.96, 1.03, q))
    shade = 0.9 + 0.1 * edge
    col = lerp3(pal["water_light"], pal["foam"], np.clip(core * 1.2, 0, 1)) * shade[..., None]
    return col, alpha


def tex_b_body(pal):
    """B: the thick water lining: 5 swells, lighter crests, goal-coloured troughs, darker toward the throat."""
    r, th, q = funnel_coords()
    n1 = pnoise(31, 2.6)
    n2 = pnoise(32, 1.5)
    a = 5 * th + twist(q, 1.25)
    warp = (sample(n1, th / TAU * 3, q * 1.4) - 0.5) * 0.8
    h = 0.5 + 0.5 * np.cos(a + warp)
    streak = sample(n2, a / TAU * 4, q * 1.3)
    hh = np.clip(h ** 0.9 + 0.35 * (streak - 0.5), 0, 1)
    crest = 0.45 * np.asarray(pal["water_mid"]) + 0.55 * np.asarray(pal["water_light"])
    col = lerp3(pal["water_mid"], crest, hh)
    col = mixc(col, lerp3(pal["water_deep"], pal["water_deep"], hh), (1 - hh) ** 1.5 * 0.6)
    depth = smooth(0.5, 1.0, np.clip(q, 0, 1))
    col = mixc(col, lerp3(pal["water_deep"], pal["water_deep"], hh) * 0.45, depth * 0.8)
    alpha = (0.86 + 0.12 * hh) * lip_fade(q, 0.02, 0.07)
    height = np.clip(0.75 * h + 0.25 * streak, 0, 1)
    return col, alpha, height


def tex_b_foam(pal):
    """B: 5 bold foam arms with lacy edges, widening at the lip and tightening into the throat."""
    r, th, q = funnel_coords()
    n1 = pnoise(41, 2.6)
    n2 = pnoise(42, 1.3)
    f1, f21 = pworley(43, 220)
    a = 5 * th + twist(q, 1.25) + 0.9
    warp = (sample(n1, th / TAU * 3, q * 1.4) - 0.5) * 1.8  # same warp family as the body, own seed
    c = np.cos(a + warp)
    edge = sample(n2, th / TAU * 10, q * 5)
    thick = 0.42 + 0.22 * smooth(0.15, 0.9, q)  # threshold: arms narrow toward the throat
    d = c - thick + (edge - 0.5) * 0.9
    core = smooth(-0.12, 0.18, d)
    holes = smooth(0.2, 0.55, sample(f1, a / TAU * 2, q * 6))
    lace = core * (1 - 0.8 * holes * (1 - smooth(0.15, 0.6, d)))
    # thin secondary foam threads between the arms
    thread = smooth(0.86, 0.97, sample(n2, a / TAU * 9 + 0.5, q * 2.2)) * 0.75
    alpha = np.clip(np.maximum(lace, thread * (1 - core)), 0, 1) * lip_fade(q, 0.03, 0.09) * (
        1 - smooth(0.97, 1.03, q)
    )
    shade = 0.86 + 0.14 * smooth(0.0, 0.5, d) * (0.7 + 0.3 * edge)
    col = lerp3(pal["water_light"], pal["foam"], np.clip(core * 1.3, 0, 1)) * shade[..., None]
    return col, alpha


def tex_lip_foam(pal):
    """B: churning foam collar where the water spills over the inside of the lip, with trailing drips."""
    r, th, q = funnel_coords()
    n1 = pnoise(51, 2.0)
    n2 = pnoise(52, 1.2)
    f1, _ = pworley(53, 300)
    a = th + twist(q, 0.5)
    edge = sample(n1, a / TAU * 9, q * 3)
    reach = 0.10 + 0.16 * edge ** 1.5  # how far down the foam tongue hangs
    band = smooth(0.012, 0.04, q) * (1 - smooth(reach * 0.6, reach, q))
    holes = smooth(0.3, 0.6, sample(f1, th / TAU * 22, q * 10)) * smooth(0.05, 0.16, q)
    alpha = np.clip(band * (1 - 0.75 * holes), 0, 1)
    shade = 0.9 + 0.1 * sample(n2, th / TAU * 30, q * 12)
    col = lerp3(pal["foam"], pal["foam"], q) * shade[..., None]
    return col, alpha


def tex_c_streaks(pal, seed, around, turns, body_alpha, gain):
    """C: fine jet streaks dragged along a tight spiral."""
    r, th, q = funnel_coords()
    n1 = pnoise(seed, 1.3)
    n2 = pnoise(seed + 1, 2.2)
    u = th / TAU + twist(q, turns, 1.2) / TAU
    v = np.clip(q, -0.2, 1.1)
    s1 = sample(n1, u * around, v * 0.16)
    s2 = sample(n1, u * around * 3 + 0.37, v * 0.4 + 0.5)
    arms = 0.5 + 0.5 * np.cos(TAU * 3 * u + (sample(n2, th / TAU * 2, v) - 0.5) * 2.0)
    val = 0.72 * s1 + 0.28 * s2
    jet = smooth(0.55, 0.65, val) * (0.55 + 0.45 * arms)
    hot = smooth(0.61, 0.73, val) * (0.5 + 0.5 * arms)
    col = lerp3(pal["water_mid"], pal["water_light"], np.clip(jet * 1.6, 0, 1))
    col = mixc(col, lerp3(pal["foam"], pal["foam"], jet), hot)
    alpha = (body_alpha * (0.5 + 0.5 * arms) + gain * jet) * lip_fade(q, 0.03, 0.10)
    alpha = alpha * (1 - 0.35 * smooth(0.9, 1.02, q))
    return col, np.clip(alpha, 0, 1)


def tex_throat(pal, mode):
    """Vortex disc at the throat (own planar UV, radius R_DISC). mode: dark | heavy | core"""
    g = ((np.arange(SIZE // 2) + 0.5) / (SIZE // 2) * 2 - 1) * 1.02
    x, y = np.meshgrid(g, -g)
    r = np.sqrt(x * x + y * y)
    th = np.arctan2(y, x)
    n1 = pnoise(61, 2.0)
    n2 = pnoise(62, 1.3)
    rl = np.log(r + 0.06)
    a = 3 * th - 5.0 * rl
    warp = (sample(n1, th / TAU * 2, r * 1.2) - 0.5) * 1.5
    c = np.cos(a + warp)
    edge = sample(n2, a / TAU * 3, r * 3)
    arm = smooth(0.25, 0.75, c + (edge - 0.5) * 0.8)
    if mode == "core":
        base = lerp3(pal["water_mid"], pal["glow"], smooth(1.0, 0.45, r))
        base = mixc(base, lerp3(pal["foam"], pal["foam"], r), smooth(0.8, 0.2, r))
        col = mixc(base, lerp3(pal["water_deep"], pal["water_deep"], r), (1 - arm) * 0.35 * smooth(0.15, 0.6, r))
    else:
        dark = np.asarray(pal["inner_dark"])
        deep = np.asarray(pal["water_deep"])
        base = lerp3(dark * 0.3, deep * (0.45 if mode == "heavy" else 0.22), smooth(0.45, 1.0, r))
        strength = 0.75 if mode == "heavy" else 0.4
        fo = arm * smooth(0.45, 0.95, r) * strength
        col = mixc(base, lerp3(pal["water_light"], pal["foam"], arm), fo)
        hole = smooth(0.62, 0.25, r)
        col = col * (1 - 0.95 * hole)[..., None]
    alpha = 1 - smooth(0.97, 1.0, r)
    if mode == "core":
        alpha = smooth(1.0, 0.5, r)  # soft glow: no hard disc edge
    return col, alpha


def main():
    out = sys.argv[1]
    colour = sys.argv[2] if len(sys.argv) > 2 else "orange"
    pal = PALETTES[colour]
    os.makedirs(out, exist_ok=True)
    p = lambda name: os.path.join(out, f"{colour}_{name}.png")  # noqa: E731
    save(p("inner"), *tex_inner(pal))
    save(p("a_glaze"), *tex_a_glaze(pal))
    save(p("a_rings"), *tex_a_rings(pal))
    col, alpha, height = tex_b_body(pal)
    save(p("b_body"), col, alpha)
    save_gray(p("b_body_height"), height)
    save(p("b_foam"), *tex_b_foam(pal))
    save(p("lip_foam"), *tex_lip_foam(pal))
    save(p("c_streaks1"), *tex_c_streaks(pal, 71, 6, 0.9, 0.2, 1.0))
    save(p("c_streaks2"), *tex_c_streaks(pal, 81, 10, 1.25, 0.0, 1.0))
    for mode in ("dark", "heavy", "core"):
        save(p(f"throat_{mode}"), *tex_throat(pal, mode))
    print("textures written to", out)


if __name__ == "__main__":
    main()
