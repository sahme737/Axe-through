"""Game textures for the goal whirlpool (option B "Heavy whirlpool"), team neutral.

    python3 tools/blender/goal/game_textures.py [out_dir]      (default: assets/textures/pbr)

One set serves both teams: every map is white / grey with alpha, and the team colour comes from the
MeshPart (Config.Goal.Whirlpool):
- GoalWaterBody_Color  (AlphaMode Overlay, opaque part): alpha = how far the part colour is replaced.
  White on the swell crests and the foam fringe under the lip, near black toward the throat, clear in
  the troughs, so the part colour (a lighter blend of the goal colour) is the water itself.
- GoalWaterBody_Normal / _Roughness: swell + streak relief (OpenGL / +Y), wet water and matte foam.
- GoalFoamArms_Color, GoalLipFoam_Color (AlphaMode Transparency): white foam, near-binary alpha.
- GoalThroat_Color (Overlay, 512): foam swirl over the part colour, fading to a black hole.
- GoalWaterMatte_Roughness (64): flat matte roughness for the foam layers and the throat.
- GoalWaterLow_Color (Overlay): body + foam arms + lip foam baked into one opaque map (Low tier).

The planar mapping and the spiral law come from tools/meshgen/goalwater.py, which builds the meshes.
"""
import math
import os
import sys

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(ROOT, "tools", "meshgen"))

import goalwater as GW  # noqa: E402
import textures as T  # noqa: E402

TAU = 2 * math.pi
SIZE = 1024
smooth, sample, pnoise, pworley = T.smooth, T.sample, T.pnoise, T.pworley


def coords(size=SIZE):
    """r, theta, q (0 at the mouth plane, 1 at the throat) of each texel on the straight collision cone."""
    g = ((np.arange(size) + 0.5) / size * 2 - 1) * GW.R_UV
    x, y = np.meshgrid(g, -g)  # row 0 = +Y (v = 1), like tools/meshgen/tex3.py
    r = np.sqrt(x * x + y * y)
    th = np.arctan2(y, x)
    q = (GW.MOUTH_R - r) / (GW.MOUTH_R - GW.THROAT_R)
    return r, th, q


def twist(q, turns=GW.SWELL_TURNS, bend=GW.SWELL_BEND):
    qc = np.clip(q, 0, 1.05)
    return TAU * turns * (qc + bend * qc * qc) / (1 + bend)


def save_rgba(path, grey, alpha):
    g = np.clip(grey, 0, 1)
    rgba = np.stack([g, g, g, np.clip(alpha, 0, 1)], 2)
    Image.fromarray((rgba * 255 + 0.5).astype(np.uint8), "RGBA").save(path)


def save_grey(path, v):
    Image.fromarray((np.clip(v, 0, 1) * 255 + 0.5).astype(np.uint8), "L").convert("RGB").save(path)


def overlay(white, dark, dark_value=0.03):
    """Grey + alpha so that Overlay gives: part * (1-white)(1-dark) + white*(1-dark) + dark_value*dark."""
    a = 1 - (1 - white) * (1 - dark)
    grey = (white * (1 - dark) + dark_value * dark) / np.maximum(a, 1e-4)
    return np.where(a > 1e-4, grey, 1.0), a


# ------------------------------------------------------------------ layers
def body_fields():
    _, th, q = coords()
    n1, n2 = pnoise(31, 2.6), pnoise(32, 1.5)
    a = GW.SWELL_ARMS * th + twist(q)
    warp = (sample(n1, th / TAU * 3, q * 1.4) - 0.5) * 0.6  # small, so the crests sit on the mesh swells
    h = 0.5 + 0.5 * np.cos(a + warp)
    streak = sample(n2, a / TAU * 4, q * 1.3)
    hh = np.clip(h**0.9 + 0.35 * (streak - 0.5), 0, 1)
    # thin foam fringe that hides the shell's top edge under the lip
    fringe_edge = 0.045 + 0.03 * sample(n2, th / TAU * 24, 0.3)
    fringe = 1 - smooth(fringe_edge * 0.6, fringe_edge, q)
    white = np.maximum(0.62 * hh**1.25, 0.95 * fringe)
    dark = 0.8 * smooth(0.5, 1.0, np.clip(q, 0, 1))
    height = np.clip(0.75 * h + 0.25 * streak, 0, 1)
    rough = 0.15 + 0.5 * fringe + 0.1 * smooth(0.5, 0.62, white)
    return white, dark, height, rough


def foam_alpha():
    _, th, q = coords()
    n1, n2 = pnoise(41, 2.6), pnoise(42, 1.3)
    f1, _ = pworley(43, 220)
    a = GW.SWELL_ARMS * th + twist(q) + 0.9
    warp = (sample(n1, th / TAU * 3, q * 1.4) - 0.5) * 1.8
    c = np.cos(a + warp)
    edge = sample(n2, th / TAU * 10, q * 5)
    thick = 0.42 + 0.22 * smooth(0.15, 0.9, q)
    d = c - thick + (edge - 0.5) * 0.9
    core = smooth(-0.04, 0.10, d)  # tighter than the preview: near-binary alpha sorts better
    holes = smooth(0.3, 0.5, sample(f1, a / TAU * 2, q * 6))
    lace = core * (1 - 0.9 * holes * (1 - smooth(0.15, 0.5, d)))
    thread = smooth(0.90, 0.96, sample(n2, a / TAU * 9 + 0.5, q * 2.2)) * 0.8
    alpha = np.clip(np.maximum(lace, thread * (1 - core)), 0, 1)
    q0, q1 = GW.FOAM_D0 / GW.DEPTH, GW.FOAM_D1 / GW.DEPTH
    alpha = alpha * smooth(q0 + 0.01, q0 + 0.05, q) * (1 - smooth(q1 - 0.04, q1 - 0.01, q))
    shade = 0.88 + 0.12 * smooth(0.0, 0.5, d) * (0.7 + 0.3 * edge)
    return alpha, shade


def lip_alpha():
    _, th, q = coords()
    n1, n2 = pnoise(51, 2.0), pnoise(52, 1.2)
    f1, _ = pworley(53, 300)
    a = th + twist(q, 0.5)
    edge = sample(n1, a / TAU * 9, q * 3)
    q0 = GW.LIP_D0 / GW.DEPTH
    reach = q0 + 0.07 + 0.16 * edge**1.5  # how far down each foam tongue hangs
    band = smooth(q0 + 0.004, q0 + 0.02, q) * (1 - smooth(reach - 0.035, reach, q))
    holes = smooth(0.35, 0.55, sample(f1, th / TAU * 22, q * 10)) * smooth(q0 + 0.04, q0 + 0.12, q)
    alpha = np.clip(band * (1 - 0.85 * holes), 0, 1)
    shade = 0.9 + 0.1 * sample(n2, th / TAU * 30, q * 12)
    return alpha, shade


def throat_fields(size=512):
    g = ((np.arange(size) + 0.5) / size * 2 - 1) * GW.THROAT_UV
    x, y = np.meshgrid(g, -g)
    r = np.sqrt(x * x + y * y)
    th = np.arctan2(y, x)
    n1, n2 = pnoise(61, 2.0), pnoise(62, 1.3)
    a = 3 * th - 5.0 * np.log(r + 0.06)
    warp = (sample(n1, th / TAU * 2, r * 1.2) - 0.5) * 1.5
    c = np.cos(a + warp)
    edge = sample(n2, a / TAU * 3, r * 3)
    arm = smooth(0.3, 0.7, c + (edge - 0.5) * 0.8)
    white = 0.6 * arm * smooth(0.45, 0.95, r)
    dark = np.maximum(smooth(0.62, 0.22, r), 0.35 * (1 - smooth(0.6, 1.0, r)))
    return white, dark


def normal_map(height, strength=9.0):
    """Tangent-space normal (OpenGL, +Y = +V) from the height field; U = +X, V = +Y of the planar map."""
    h = gaussian_filter(height.astype(np.float64), 3.0, mode="wrap")  # broad swells, no pixel grit
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5
    dy = (np.roll(h, 1, 0) - np.roll(h, -1, 0)) * 0.5  # +V is up the image
    n = np.stack([-dx * strength, -dy * strength, np.ones_like(h)], 2)
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return Image.fromarray(((n * 0.5 + 0.5) * 255 + 0.5).astype(np.uint8), "RGB")


def soften(alpha, sigma=3.0, lo=0.18, hi=0.82):
    """Feathers an alpha field: the grainy near-binary edges read as jagged cut-outs in the engine."""
    from scipy.ndimage import gaussian_filter

    return smooth(lo, hi, gaussian_filter(alpha, sigma, mode="wrap"))


def main():
    out = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else os.path.join(ROOT, "assets", "textures", "pbr")
    os.makedirs(out, exist_ok=True)
    p = lambda name: os.path.join(out, name)  # noqa: E731

    white, dark, height, rough = body_fields()
    white = soften(white, 2.0, 0.05, 0.95)
    save_rgba(p("GoalWaterBody_Color.png"), *overlay(white, dark))
    normal_map(height).save(p("GoalWaterBody_Normal.png"))
    save_grey(p("GoalWaterBody_Roughness.png"), rough)

    fa, fshade = foam_alpha()
    fa = soften(fa)
    save_rgba(p("GoalFoamArms_Color.png"), fshade, fa)
    la, lshade = lip_alpha()
    la = soften(la, 2.0)
    save_rgba(p("GoalLipFoam_Color.png"), lshade, la)

    tw, td = throat_fields()
    save_rgba(p("GoalThroat_Color.png"), *overlay(tw, td))
    # flat matte roughness for the foam layers and the throat (64 px is plenty)
    save_grey(p("GoalWaterMatte_Roughness.png"), np.full((64, 64), 0.75))

    # Low tier: everything on one opaque shell
    baked = np.maximum(white, np.maximum(fa * fshade, la * lshade) * 0.97)
    save_rgba(p("GoalWaterLow_Color.png"), *overlay(baked, dark * (1 - 0.8 * np.maximum(fa, la))))
    print("goal whirlpool textures written to", out)


if __name__ == "__main__":
    main()
