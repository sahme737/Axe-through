"""Duckball environment textures (numpy + PIL), all 1024 px and tiling:

  assets/textures/pbr/Sandstone_Color.png      light warm stone: mottling, fine grain, rain streaks
  assets/textures/pbr/Sandstone_Normal.png     grain and pits (OpenGL-style, +Y up, as Roblox expects)
  assets/textures/pbr/Sandstone_Roughness.png  matte, a little smoother on the streaks
  assets/textures/pool_tile_teal.png           teal pool floor: 4 x 4 tiles, grout, soft caustics

The sandstone colour map is kept light and nearly neutral on purpose: Roblox multiplies a
MaterialVariant's colour map by the part colour, so the look's SandWall colour still decides the
tone. Panel seams are NOT baked in: Roblox tiles a material per part, so baked seams would not
line up across the wall's curved steps; the seams stay thin parts (Config.LookExtras).

Run:  python3 tools/blender/env/textures.py [assets_dir] [preview_dir]
"""
import os
import sys
import numpy as np
from PIL import Image

N = 1024
HERE = os.path.dirname(os.path.abspath(__file__))
ASSETS = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, '..', '..', '..', 'assets', 'textures')
PREVIEW = sys.argv[2] if len(sys.argv) > 2 else None


def _hash(ix, iy, seed):
    h = (ix.astype(np.int64) * 374761393 + iy.astype(np.int64) * 668265263 + seed * 97531) & 0xFFFFFFFF
    h = (h ^ (h >> 13)) * 1274126177 & 0xFFFFFFFF
    return (h ^ (h >> 16)) & 0xFFFFFFFF


def perlin(x, y, px, py, seed):
    """Gradient noise that repeats every px, py lattice cells."""
    x0 = np.floor(x)
    y0 = np.floor(y)
    fx = x - x0
    fy = y - y0
    ix = x0.astype(np.int64)
    iy = y0.astype(np.int64)

    def grad(dx, dy):
        h = _hash((ix + dx) % px, (iy + dy) % py, seed)
        ang = h.astype(np.float64) * (2 * np.pi / 4294967296.0)
        return np.cos(ang) * (fx - dx) + np.sin(ang) * (fy - dy)

    u = fx * fx * fx * (fx * (fx * 6 - 15) + 10)
    v = fy * fy * fy * (fy * (fy * 6 - 15) + 10)
    a = grad(0, 0) * (1 - u) + grad(1, 0) * u
    b = grad(0, 1) * (1 - u) + grad(1, 1) * u
    return (a * (1 - v) + b * v) * 1.41


def fbm(u, v, fx, fy, seed, octaves=5, gain=0.5):
    """Tiling fBm over u, v in 0..1 with fx, fy cells across the tile at the first octave."""
    total = np.zeros_like(u)
    amp, norm = 1.0, 0.0
    for o in range(octaves):
        total += amp * perlin(u * fx, v * fy, fx, fy, seed + o * 13)
        norm += amp
        amp *= gain
        fx *= 2
        fy *= 2
    return total / norm


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def grid():
    c = (np.arange(N) + 0.5) / N
    return np.meshgrid(c, c)


def save(arr, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    Image.fromarray((np.clip(arr, 0, 1) * 255 + 0.5).astype(np.uint8)).save(path, optimize=True)
    print('wrote', os.path.relpath(path))


def normal_from_height(h, strength):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * N
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5 * N
    nx = -dx * strength
    ny = dy * strength  # image y runs down; +Y (green) points up the texture
    nz = np.ones_like(h)
    ln = np.sqrt(nx * nx + ny * ny + nz * nz)
    return np.stack([nx / ln, ny / ln, nz / ln], -1) * 0.5 + 0.5


def sandstone():
    u, v = grid()
    mottle = fbm(u, v, 3, 3, 1, 5)  # broad cloudy tone
    patch = fbm(u, v, 7, 7, 5, 4)
    grain = fbm(u, v, 96, 96, 9, 3, 0.6)  # sand grain
    # rain streaks: noise stretched down the wall (v runs down), fading from the top of the tile
    streak = fbm(u, v, 40, 2, 21, 4)
    streak2 = fbm(u, v, 90, 3, 27, 3)
    streaks = smooth(0.12, 0.5, streak) * 0.7 + smooth(0.2, 0.55, streak2) * 0.3
    # sedimentary bands, wavy and faint
    wob = fbm(u, v, 2, 2, 33, 3) * 0.06
    bands = np.sin((v + wob) * 2 * np.pi * 9 + fbm(u, v, 4, 4, 41, 3) * 2.0)
    # pits
    pit_n = fbm(u, v, 48, 48, 55, 2, 0.5)
    pits = smooth(0.5, 0.68, pit_n)

    base = np.array([0.925, 0.895, 0.845])
    warm = np.array([0.965, 0.915, 0.835])
    cool = np.array([0.845, 0.83, 0.80])
    t = np.clip(0.5 + mottle * 0.9 + patch * 0.35, 0, 1)
    col = cool + (warm - cool) * t[..., None]
    col = col * 0.55 + base * 0.45
    col *= (1 + grain * 0.07)[..., None]
    col *= (1 + bands * 0.008)[..., None]
    col *= (1 - streaks * 0.085)[..., None] * np.array([1.0, 0.995, 0.985])
    col *= (1 - pits * 0.07)[..., None]
    save(col, os.path.join(ASSETS, 'pbr', 'Sandstone_Color.png'))

    height = grain * 0.35 + patch * 0.25 - pits * 0.5 + bands * 0.03
    save(normal_from_height(height, 0.006), os.path.join(ASSETS, 'pbr', 'Sandstone_Normal.png'))

    rough = 0.86 + grain * 0.06 - streaks * 0.07 + pits * 0.05
    save(np.repeat(np.clip(rough, 0, 1)[..., None], 3, -1), os.path.join(ASSETS, 'pbr', 'Sandstone_Roughness.png'))
    return col


def pool_tile():
    u, v = grid()
    cells = 4
    cu = (u * cells) % 1
    cv = (v * cells) % 1
    edge = np.minimum(np.minimum(cu, 1 - cu), np.minimum(cv, 1 - cv))  # 0 at the grout
    grout = 1 - smooth(0.012, 0.03, edge)
    bevel = 1 - smooth(0.03, 0.09, edge)
    # every tile a slightly different tone
    iu = np.floor(u * cells).astype(np.int64)
    iv = np.floor(v * cells).astype(np.int64)
    tone = (_hash(iu, iv, 7).astype(np.float64) / 4294967296.0 - 0.5) * 0.07
    mottle = fbm(u, v, 5, 5, 3, 4)
    # caustics: bright thin network from ridged noise, warped
    wx = fbm(u, v, 4, 4, 61, 3) * 0.08
    wy = fbm(u, v, 4, 4, 67, 3) * 0.08
    r1 = 1 - np.abs(fbm((u + wx) % 1, (v + wy) % 1, 9, 9, 71, 3)) * 2.6
    r2 = 1 - np.abs(fbm((u - wy) % 1, (v + wx) % 1, 13, 13, 79, 2)) * 2.6
    caust = smooth(0.62, 1.0, np.clip(r1, 0, 1)) * 0.7 + smooth(0.7, 1.0, np.clip(r2, 0, 1)) * 0.4

    deep = np.array([0.20, 0.60, 0.585])
    light = np.array([0.36, 0.78, 0.74])
    t = np.clip(0.5 + mottle * 0.8 + tone * 4, 0, 1)
    col = deep + (light - deep) * t[..., None]
    col *= (1 - bevel * 0.10)[..., None]
    col = col + caust[..., None] * np.array([0.09, 0.12, 0.115]) * (1 - grout)[..., None]
    grout_col = np.array([0.09, 0.36, 0.37])
    col = col * (1 - grout)[..., None] + grout_col * grout[..., None]
    save(col, os.path.join(ASSETS, 'pool_tile_teal.png'))
    return col


def main():
    sand = sandstone()
    pool = pool_tile()
    if PREVIEW:
        os.makedirs(PREVIEW, exist_ok=True)
        # swatches: each texture tiled 2 x 2 (so the repeat can be judged), sandstone also tinted
        # by the Trailer look's wall colour and by a simple light from the normal map
        nrm = np.asarray(Image.open(os.path.join(ASSETS, 'pbr', 'Sandstone_Normal.png'))).astype(np.float64) / 255 * 2 - 1
        rough = np.asarray(Image.open(os.path.join(ASSETS, 'pbr', 'Sandstone_Roughness.png'))).astype(np.float64) / 255
        light = np.array([-0.5, 0.6, 0.62])
        light /= np.linalg.norm(light)
        lit = np.clip((nrm @ light) / light[2], 0, 2)[..., None]
        tint = np.array([192, 166, 128]) / 255.0
        tinted = sand * tint * lit * 1.18

        def tile2(a):
            return np.tile(a, (2, 2, 1))[::2, ::2]

        panels = [tile2(sand), tile2(tinted), tile2(nrm * 0.5 + 0.5), tile2(rough), tile2(pool)]
        sheet = np.concatenate(panels, 1)
        Image.fromarray((np.clip(sheet, 0, 1) * 255).astype(np.uint8)).resize((2000, 400), Image.LANCZOS).save(os.path.join(PREVIEW, 'texture_swatches.jpg'), quality=90)
        print('wrote preview')


if __name__ == '__main__':
    main()
