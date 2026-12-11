"""Duckball skybox: six 1024 px faces for a Roblox Sky (SkyboxBk/Dn/Ft/Lf/Rt/Up).

A partly cloudy afternoon sky with a warm hazy horizon, matched to the trailer. Everything is a
function of the view direction, so the faces meet without seams by construction. No sun disc is
painted: Roblox draws its own sun (Sky.CelestialBodiesShown) at the Lighting clock time; only the
cloud shading and a soft glow lean toward SUN_DIR.

Face convention assumed (seen from inside the cube, images upright, not mirrored):
    Ft -> -Z   Bk -> +Z   Rt -> +X   Lf -> -X   Up -> +Y   Dn -> -Y
    Up: top edge of the image meets Bk (+Z), right edge meets Rt (+X)
    Dn: top edge of the image meets Ft (-Z), right edge meets Rt (+X)
If Studio shows the Up or Dn face turned, change UP_TURNS / DN_TURNS (quarter turns clockwise)
and run again. If the lit side of the clouds is on the wrong side, set SUN_DIR from
`print(game.Lighting:GetSunDirection())` in Studio.

Run:  python3 tools/blender/env/skybox.py [out_dir] [preview_dir]
Writes sky_bk.png ... sky_up.png (assets/textures/sky by default) and, with a preview dir,
skybox_equirect.jpg, skybox_views.jpg (perspective views across face edges and corners).
"""
import os
import sys
import numpy as np
from PIL import Image

SIZE = int(os.environ.get('SKY_SIZE', '1024'))
SS = 1  # supersampling (the sky is soft; 1 is enough)
SUN_DIR = np.array([-0.35, 0.67, -0.65])  # toward the sun (about 42 degrees up, on the -Z side)
SUN_DIR = SUN_DIR / np.linalg.norm(SUN_DIR)
UP_TURNS = 0
DN_TURNS = 0

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, '..', '..', '..', 'assets', 'textures', 'sky')
PREVIEW = sys.argv[2] if len(sys.argv) > 2 else None

# (forward, right, up) of each face as seen from inside
FACES = {
    'ft': ((0, 0, -1), (1, 0, 0), (0, 1, 0)),
    'bk': ((0, 0, 1), (-1, 0, 0), (0, 1, 0)),
    'rt': ((1, 0, 0), (0, 0, 1), (0, 1, 0)),
    'lf': ((-1, 0, 0), (0, 0, -1), (0, 1, 0)),
    'up': ((0, 1, 0), (1, 0, 0), (0, 0, 1)),
    'dn': ((0, -1, 0), (1, 0, 0), (0, 0, -1)),
}


# ---- gradient noise ----------------------------------------------------------------------------
def _hash(ix, iy, seed):
    h = (ix.astype(np.int64) * 374761393 + iy.astype(np.int64) * 668265263 + (seed * 2654435761 % 2147483647)) & 0xFFFFFFFF
    h = (h ^ (h >> 13)) * 1274126177 & 0xFFFFFFFF
    return (h ^ (h >> 16)) & 0xFFFFFFFF


def perlin(x, y, seed):
    x0 = np.floor(x)
    y0 = np.floor(y)
    fx = x - x0
    fy = y - y0
    ix = x0.astype(np.int64)
    iy = y0.astype(np.int64)

    def grad(dx, dy):
        h = _hash(ix + dx, iy + dy, seed)
        ang = h.astype(np.float64) * (2 * np.pi / 4294967296.0)
        return np.cos(ang) * (fx - dx) + np.sin(ang) * (fy - dy)

    u = fx * fx * fx * (fx * (fx * 6 - 15) + 10)
    v = fy * fy * fy * (fy * (fy * 6 - 15) + 10)
    a = grad(0, 0) * (1 - u) + grad(1, 0) * u
    b = grad(0, 1) * (1 - u) + grad(1, 1) * u
    return (a * (1 - v) + b * v) * 1.41


def fbm(x, y, seed, octaves=6, gain=0.5, lac=2.03):
    total = np.zeros_like(x)
    amp = 1.0
    norm = 0.0
    for o in range(octaves):
        total += amp * perlin(x, y, seed + o * 17)
        norm += amp
        amp *= gain
        x = x * lac + 31.7
        y = y * lac - 12.3
    return total / norm


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return a + (b - a) * t[..., None]


def rgb(r, g, b):
    return np.array([r, g, b], dtype=np.float64) / 255.0


# ---- the sky -----------------------------------------------------------------------------------
ZENITH = rgb(88, 118, 158)
MID = rgb(148, 170, 194)
HORIZON = rgb(226, 212, 190)  # warm haze
GROUND = rgb(196, 178, 148)
GROUND_DEEP = rgb(150, 132, 106)
CLOUD_LIT = rgb(252, 247, 238)
CLOUD_MID = rgb(188, 190, 198)
CLOUD_DARK = rgb(112, 120, 136)


def cloud_density(d, sun_shift=0.0):
    """Cloud cover 0..1 for unit directions d (N,3); the layer is a gently curved sheet."""
    y = np.maximum(d[:, 1], 0.0)
    k = 1.6 / (y + 0.22)
    px = d[:, 0] * k + SUN_DIR[0] * sun_shift
    pz = d[:, 2] * k + SUN_DIR[2] * sun_shift
    # warp so the cells are not round blobs
    wx = fbm(px * 0.35 + 5.1, pz * 0.35 - 2.2, 3, 3)
    wz = fbm(px * 0.35 - 7.4, pz * 0.35 + 9.6, 4, 3)
    qx = px + wx * 0.45
    qz = pz + wz * 0.45
    big = fbm(qx * 0.42, qz * 0.42, 11, 6)  # cumulus masses
    detail = fbm(qx * 1.7, qz * 1.7, 23, 5)
    n = big * 0.82 + detail * 0.3
    cover = smooth(-0.12, 0.2, n)
    return cover, n


def sky(d):
    """Colours (N,3) for unit directions d (N,3)."""
    e = np.arcsin(np.clip(d[:, 1], -1, 1))  # elevation
    up = np.clip(e / (np.pi / 2), 0, 1)
    # clear-sky gradient: warm haze at the horizon, grey-blue above, deeper overhead
    col = mix(HORIZON, MID, smooth(0.0, 0.16, up))
    col = mix(col, ZENITH, smooth(0.15, 0.85, up))
    sun = np.clip(d @ SUN_DIR, 0, 1)
    col = col + (sun ** 5)[:, None] * rgb(52, 44, 30) * 0.45

    # cumulus
    cover, n = cloud_density(d)
    lit_cover, _ = cloud_density(d, 0.28)  # density a step toward the sun: less there = this side is lit
    # thin edges are bright, thick middles grey; a gentle push toward the sun side
    thick = smooth(0.0, 0.45, n)
    light = 1.0 - 0.8 * thick + np.clip(cover - lit_cover, -0.12, 0.3) * 0.9
    light = np.clip(light * (0.85 + 0.15 * sun ** 2), 0, 1)
    ccol = mix(CLOUD_DARK, CLOUD_MID, smooth(0.0, 0.5, light))
    ccol = mix(ccol, CLOUD_LIT, smooth(0.45, 1.0, light))
    # clouds sink into the haze near the horizon
    haze = smooth(0.0, 0.1, up)
    ccol = mix(HORIZON * 0.98, ccol, 0.25 + 0.75 * haze)
    alpha = cover * (0.35 + 0.65 * haze) * smooth(-0.01, 0.03, up)
    col = mix(col, ccol, alpha * 0.96)

    # thin high cirrus veil
    k = 1.0 / (np.maximum(d[:, 1], 0) + 0.25)
    cx, cz = d[:, 0] * k, d[:, 2] * k
    veil = fbm(cx * 0.9 + 40, cz * 3.2 - 8, 51, 5)
    veil = smooth(0.05, 0.5, veil) * 0.22 * smooth(0.05, 0.3, up)
    col = mix(col, CLOUD_LIT, veil * (1 - alpha))

    # below the horizon: desert haze
    down = np.clip(-e / (np.pi / 2), 0, 1)
    g = mix(HORIZON, GROUND, smooth(0.0, 0.12, down))
    g = mix(g, GROUND_DEEP, smooth(0.1, 0.9, down))
    col = np.where((e < 0)[:, None], g, col)
    # a soft band exactly at the horizon so the join never shows
    band = np.exp(-(e / 0.035) ** 2) * 0.55
    col = mix(col, HORIZON, band)
    return np.clip(col, 0, 1)


def face_dirs(name, n):
    f, r, u = (np.array(v, dtype=np.float64) for v in FACES[name])
    c = (np.arange(n) + 0.5) / n * 2 - 1
    s, t = np.meshgrid(c, -c)
    d = f[None, None, :] + s[..., None] * r + t[..., None] * u
    d = d.reshape(-1, 3)
    return d / np.linalg.norm(d, axis=1, keepdims=True)


def to_srgb(lin):
    # colours above are authored in display space already
    return (np.clip(lin, 0, 1) * 255 + 0.5).astype(np.uint8)


def render_faces():
    faces = {}
    n = SIZE * SS
    for name in FACES:
        col = sky(face_dirs(name, n)).reshape(n, n, 3)
        im = Image.fromarray(to_srgb(col)).resize((SIZE, SIZE), Image.LANCZOS)
        turns = UP_TURNS if name == 'up' else DN_TURNS if name == 'dn' else 0
        if turns:
            im = im.rotate(-90 * turns)
        faces[name] = im
        print('rendered', name)
    return faces


# ---- checks: look the six images up again by direction (independent of face_dirs) ----------------
def sample(faces, d):
    arr = {k: np.asarray(v.rotate(90 * (UP_TURNS if k == 'up' else DN_TURNS if k == 'dn' else 0))).astype(np.float64) for k, v in faces.items()}
    out = np.zeros((d.shape[0], 3))
    best = np.full(d.shape[0], -2.0)
    which = np.zeros(d.shape[0], dtype=np.int64)
    names = list(FACES)
    for i, name in enumerate(names):
        f = np.array(FACES[name][0], dtype=np.float64)
        dot = d @ f
        m = dot > best
        best[m] = dot[m]
        which[m] = i
    for i, name in enumerate(names):
        m = which == i
        f, r, u = (np.array(v, dtype=np.float64) for v in FACES[name])
        dd = d[m]
        w = dd @ f
        s = (dd @ r) / w
        t = (dd @ u) / w
        x = np.clip(((s + 1) / 2 * SIZE).astype(np.int64), 0, SIZE - 1)
        y = np.clip(((1 - t) / 2 * SIZE).astype(np.int64), 0, SIZE - 1)
        out[m] = arr[name][y, x]
    return out


def equirect(faces, w=2048, h=1024):
    lon = (np.arange(w) + 0.5) / w * 2 * np.pi - np.pi
    lat = np.pi / 2 - (np.arange(h) + 0.5) / h * np.pi
    lon, lat = np.meshgrid(lon, lat)
    d = np.stack([np.sin(lon) * np.cos(lat), np.sin(lat), -np.cos(lon) * np.cos(lat)], -1).reshape(-1, 3)
    return Image.fromarray(sample(faces, d).reshape(h, w, 3).astype(np.uint8))


def view(faces, yaw, pitch, fov=80, w=640, h=360):
    f = 1 / np.tan(np.radians(fov) / 2)
    xs = ((np.arange(w) + 0.5) / w * 2 - 1) * (w / h)
    ys = 1 - (np.arange(h) + 0.5) / h * 2
    xs, ys = np.meshgrid(xs, ys)
    d = np.stack([xs, ys, -f * np.ones_like(xs)], -1).reshape(-1, 3)
    cp, sp = np.cos(np.radians(pitch)), np.sin(np.radians(pitch))
    cy, sy = np.cos(np.radians(yaw)), np.sin(np.radians(yaw))
    rx = np.array([[1, 0, 0], [0, cp, -sp], [0, sp, cp]])
    ry = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]])
    d = d @ rx.T @ ry.T
    d /= np.linalg.norm(d, axis=1, keepdims=True)
    return Image.fromarray(sample(faces, d).reshape(h, w, 3).astype(np.uint8))


def main():
    os.makedirs(OUT, exist_ok=True)
    faces = render_faces()
    for name, im in faces.items():
        im.save(os.path.join(OUT, f'sky_{name}.png'), optimize=True)
    if PREVIEW:
        os.makedirs(PREVIEW, exist_ok=True)
        equirect(faces).save(os.path.join(PREVIEW, 'skybox_equirect.jpg'), quality=90)
        shots = [(0, 10), (45, 25), (90, 10), (135, 40), (180, 10), (225, 55), (270, 10), (315, 80), (0, -20)]
        sheet = Image.new('RGB', (640 * 3, 360 * 3))
        for i, (yaw, pitch) in enumerate(shots):
            sheet.paste(view(faces, yaw, pitch), ((i % 3) * 640, (i // 3) * 360))
        sheet.save(os.path.join(PREVIEW, 'skybox_views.jpg'), quality=90)
        print('wrote previews')


if __name__ == '__main__':
    main()
