"""Generates the custom water/arena/UI textures for Duck Duck Goal (see GRAPHICS_SPEC.md).
Run: python3 tools/texgen/gen_textures.py  -> assets/textures/*.png (RGBA, straight alpha).
Colours are mostly white so Roblox can tint them (ParticleEmitter.Color, Texture.Color3, ImageColor3)."""
import os, numpy as np
from PIL import Image, ImageDraw, ImageFilter
OUT = os.path.join(os.path.dirname(__file__), '..', '..', 'assets', 'textures')
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(7)

def save(name, rgba):
    a = np.clip(rgba, 0, 1)
    Image.fromarray((a * 255).astype(np.uint8), 'RGBA').save(os.path.join(OUT, name))
    print('wrote', name, a.shape[1], 'x', a.shape[0])

def periodic_noise(n, scale, seed):
    """Tileable noise: random field low-passed in frequency space (wraps at the edges by construction)."""
    r = np.random.default_rng(seed)
    f = np.fft.fft2(r.standard_normal((n, n)))
    ky = np.fft.fftfreq(n)[:, None]; kx = np.fft.fftfreq(n)[None, :]
    k = np.sqrt(kx * kx + ky * ky) * n
    f *= np.exp(-(k / scale) ** 2)
    v = np.real(np.fft.ifft2(f)); v -= v.mean(); v /= v.std() + 1e-9
    return v

def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1); return t * t * (3 - 2 * t)

def white(alpha, tint=(1, 1, 1)):
    h, w = alpha.shape
    out = np.zeros((h, w, 4)); out[..., 0], out[..., 1], out[..., 2] = tint; out[..., 3] = alpha
    return out

# 1. foam_patches.png - tileable floating foam (trailer 14.0 s, 36.5 s; seen from below at 2.0 s)
def foam_patches(n=1024):
    big = periodic_noise(n, 9, 1); mid = periodic_noise(n, 30, 2); fine = periodic_noise(n, 140, 3)
    v = big + 0.45 * mid + 0.22 * fine
    edge = smoothstep(1.05, 1.18, v)                        # jagged-edged islands, ~12% cover
    holes = smoothstep(0.2, 0.9, periodic_noise(n, 60, 4) + 0.3 * fine)
    body = edge * (0.55 + 0.45 * holes)                     # lacy inside, solid rim
    rim = np.clip(edge - smoothstep(1.2, 1.45, v), 0, 1)
    a = np.clip(body + 0.35 * rim, 0, 1) * 0.95
    save('foam_patches.png', white(a, (0.95, 0.97, 0.94)))
foam_patches()

# 2. foam_chunk.png - single foam blob for wake / surface foam particles
def foam_chunk(n=256):
    y, x = np.mgrid[0:n, 0:n] / n - 0.5
    r = np.sqrt(x * x + y * y) * 2
    nz = periodic_noise(n, 18, 5) * 0.25 + periodic_noise(n, 60, 6) * 0.12
    shape = smoothstep(0.95, 0.7, r + nz)
    lace = smoothstep(-0.4, 0.6, periodic_noise(n, 40, 7))
    a = shape * (0.45 + 0.55 * lace)
    save('foam_chunk.png', white(a))
foam_chunk()

# 3. foam_ring.png - expanding foam ring for ripples / landing rings (5.5 s, 8.5 s from below)
def foam_ring(n=512):
    y, x = np.mgrid[0:n, 0:n] / n - 0.5
    r = np.sqrt(x * x + y * y) * 2
    nz = periodic_noise(n, 30, 8) * 0.05
    band = smoothstep(0.62, 0.8, r + nz) * smoothstep(0.98, 0.84, r + nz)
    lace = smoothstep(-0.6, 0.5, periodic_noise(n, 70, 9))
    a = band * (0.35 + 0.65 * lace)
    save('foam_ring.png', white(a))
foam_ring()

# 4. droplet_streak.png - elongated drop for VelocityParallel droplets (all splashes)
def droplet(w=64, h=256):
    y, x = np.mgrid[0:h, 0:w].astype(float)
    cx = w / 2; t = y / h                                   # head at the top (t=0), tail fades down
    width = (w * 0.32) * (1 - t) ** 0.8 + 1
    d = np.abs(x - cx) / width
    a = smoothstep(1.0, 0.4, d) * (1 - t) ** 1.3
    core = smoothstep(0.5, 0.0, d) * (1 - t) ** 3
    out = white(np.clip(a * 0.85 + core * 0.3, 0, 1))
    save('droplet_streak.png', out)
droplet()

# 5. spray_mist.png - soft streaky spray puff (mist, rooster tail body)
def mist(n=256):
    y, x = np.mgrid[0:n, 0:n] / n - 0.5
    r = np.sqrt(x * x + y * y) * 2
    nz = periodic_noise(n, 12, 10) * 0.3 + periodic_noise(n, 50, 11) * 0.15
    a = smoothstep(1.0, 0.1, r + nz * 0.5) * (0.6 + 0.4 * smoothstep(-1, 1, nz * 3))
    save('spray_mist.png', white(a * 0.9))
mist()

# 6. splash_sheet_4x4.png - 16-frame flipbook of a water sheet bursting up and breaking into
#    droplets (duck landing 11.0 s, ball drop 26.0 s). Use FlipbookLayout Grid4x4, OneShot.
def splash_sheet(cell=256):
    sheet = Image.new('RGBA', (cell * 4, cell * 4), (0, 0, 0, 0))
    r = np.random.default_rng(12)
    streaks = [(r.uniform(-1, 1), r.uniform(0.6, 1.0), r.uniform(0.6, 1.4)) for _ in range(46)]
    for f in range(16):
        t = (f + 0.5) / 16
        S = cell * 4
        im = Image.new('L', (S, S), 0); d = ImageDraw.Draw(im)
        base = (S / 2, S * 0.95)
        grow = 1 - (1 - min(1, t * 2.2)) ** 2                 # fast rise, then hangs
        fade = 1 - smoothstep(0.45, 1.0, np.array(t)).item()
        for (ang, length, wd) in streaks:
            a = ang * 0.75                                     # fan half-angle ~43 deg
            L = S * 0.85 * length * grow
            tipx = base[0] + np.sin(a) * L; tipy = base[1] - np.cos(a) * L + (t ** 2) * S * 0.25 * abs(ang)
            broken = t > 0.35
            if not broken:
                d.line([base, (tipx, tipy)], fill=int(150 * fade), width=max(2, int(S * 0.018 * wd)))
            # break the sheet into beads along the streak
            nb = 3 + int(t * 9)
            for k in range(nb):
                u = 0.35 + 0.65 * (k + 1) / nb
                px = base[0] + (tipx - base[0]) * u + r.normal(0, S * 0.01)
                py = base[1] + (tipy - base[1]) * u + r.normal(0, S * 0.01)
                rad = S * 0.007 * wd * (1.5 - u)
                d.ellipse([px - rad, py - rad * 1.6, px + rad, py + rad * 1.6], fill=int(235 * fade))
        # translucent sheet body near the base
        body = Image.new('L', (S, S), 0); bd = ImageDraw.Draw(body)
        hw = S * (0.12 + 0.3 * grow); hh = S * (0.25 + 0.4 * grow) * (1 - 0.6 * t)
        bd.polygon([(base[0] - S * 0.06, base[1]), (base[0] - hw, base[1] - hh), (base[0] + hw, base[1] - hh), (base[0] + S * 0.06, base[1])], fill=int(90 * fade))
        body = body.filter(ImageFilter.GaussianBlur(S * 0.02))
        a = np.maximum(np.asarray(im, float), np.asarray(body, float)) / 255
        tile = Image.fromarray((white(a, (0.92, 0.98, 1.0)) * 255).astype(np.uint8), 'RGBA').resize((cell, cell), Image.LANCZOS)
        sheet.paste(tile, ((f % 4) * cell, (f // 4) * cell))
    sheet.save(os.path.join(OUT, 'splash_sheet_4x4.png')); print('wrote splash_sheet_4x4.png')
splash_sheet()

# 7. bubble.png - underwater bubble (2.0 s)
def bubble(n=64):
    y, x = np.mgrid[0:n, 0:n] / n - 0.5
    r = np.sqrt(x * x + y * y) * 2
    rim = smoothstep(0.65, 0.9, r) * smoothstep(1.0, 0.9, r)
    hi = smoothstep(0.18, 0.0, np.sqrt((x + 0.17) ** 2 + (y + 0.17) ** 2))
    save('bubble.png', white(np.clip(rim * 0.9 + 0.12 * (r < 0.9) + hi, 0, 1)))
bubble()

# 8. pool_tile.png - pool floor: pale cyan tiles, darker grout (underwater 2.0 s, 8.5 s). 2x2 tiles.
def pool_tile(n=512):
    base = np.array([0.55, 0.83, 0.88]); grout = np.array([0.28, 0.55, 0.62])
    img = np.ones((n, n, 4)); img[..., :3] = base
    var = periodic_noise(n, 6, 13)[..., None] * 0.015
    img[..., :3] += var
    g = 6
    for k in (0, n // 2):
        img[:, k:k + g, :3] = grout; img[k:k + g, :, :3] = grout
    save('pool_tile.png', img)
pool_tile()

# 9. chevron_overlay.png - white ">>>" chevrons for the banner strips (4.0 s, 9.5 s). Lay over a
#    saturated base colour at ~45% so the stripes read as the pale tone of the same hue.
def chevron(w=512, h=128, count=4):
    S = 4; im = Image.new('L', (w * S, h * S), 0); d = ImageDraw.Draw(im)
    pitch = w * S / count; th = pitch * 0.32
    for i in range(count + 1):
        x0 = i * pitch - pitch * 0.25
        pts = [(x0, 0), (x0 + th, 0), (x0 + th + h * S * 0.5, h * S / 2), (x0 + th, h * S), (x0, h * S), (x0 + h * S * 0.5, h * S / 2)]
        d.polygon(pts, fill=255)
    im = im.resize((w, h), Image.LANCZOS)
    save('chevron_overlay.png', white(np.asarray(im, float) / 255))
chevron()

# 10. crowd_row.png - one row of tiny seated duck fans, transparent background (9.5 s, 36.5 s).
#     Mix from the trailer: ~62% yellow, 14% blue, 14% red/orange, 10% white/pink.
def crowd_row(w=1024, h=128, n=22, seed=14):
    r = np.random.default_rng(seed)
    pal = [((246, 214, 52), 0.62), ((240, 196, 40), 0.0), ((84, 120, 220), 0.14), ((232, 88, 54), 0.10), ((250, 140, 60), 0.04), ((245, 240, 230), 0.06), ((240, 150, 170), 0.04)]
    cols = [p[0] for p in pal if p[1] > 0]; probs = np.array([p[1] for p in pal if p[1] > 0]); probs /= probs.sum()
    S = 4; im = Image.new('RGBA', (w * S, h * S), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    step = w * S / n
    for i in range(n):
        if r.random() < 0.06: continue
        c = np.array(cols[r.choice(len(cols), p=probs)]); shade = tuple(int(v) for v in c * 0.72)
        cx = (i + 0.5) * step + r.normal(0, step * 0.08); by = h * S * 0.97
        bw = step * 0.36; bh = h * S * 0.36
        d.ellipse([cx - bw, by - bh * 1.35, cx + bw, by], fill=tuple(c) + (255,))            # body
        d.ellipse([cx - bw, by - bh * 0.55, cx + bw, by], fill=shade + (255,))               # lower shade
        hr = bw * 0.62; hy = by - bh * 1.45 - hr * 0.6 - r.uniform(0, bh * 0.15)
        d.ellipse([cx - hr, hy - hr, cx + hr, hy + hr], fill=tuple(c) + (255,))               # head
        d.polygon([(cx - hr * 0.3, hy + hr * 0.1), (cx + hr * 0.3, hy + hr * 0.1), (cx, hy + hr * 0.75)], fill=(255, 140, 30, 255))  # beak, facing camera
    im.resize((w, h), Image.LANCZOS).save(os.path.join(OUT, 'crowd_row.png')); print('wrote crowd_row.png')
crowd_row()

# 11. net_grid.png - dome cable net: one cell, thin dark line on two edges (32.0 s)
def net_grid(n=256):
    a = np.zeros((n, n)); lw = 3
    a[:, :lw] = 1; a[:lw, :] = 1
    out = white(a * 0.85, (0.33, 0.31, 0.32)); save('net_grid.png', out)
net_grid()

# 12. ring_glow.png - team ring under a duck: thin bright ring with soft glow (14.0 s). Tint with ImageColor3.
def ring_glow(n=512):
    y, x = np.mgrid[0:n, 0:n] / n - 0.5
    r = np.sqrt(x * x + y * y) * 2
    core = np.exp(-((r - 0.86) / 0.022) ** 2)
    glow = np.exp(-((r - 0.86) / 0.08) ** 2) * 0.45
    fill = (r < 0.86) * 0.08
    rgba = white(np.clip(core + glow + fill, 0, 1))
    rgba[..., :3] = np.clip(0.75 + 0.25 * core, 0, 1)[..., None]   # white-hot core
    save('ring_glow.png', rgba)
ring_glow()

# 13. landing_dashes.png - dashed white landing circle (1.0 s, 14.0 s): 12 thick rounded dashes
def landing(n=512, dashes=12):
    S = 4; im = Image.new('L', (n * S, n * S), 0); d = ImageDraw.Draw(im)
    R = n * S * 0.44; w = n * S * 0.035
    for i in range(dashes):
        a0 = i / dashes * 360; d.arc([n * S / 2 - R, n * S / 2 - R, n * S / 2 + R, n * S / 2 + R], a0, a0 + 360 / dashes * 0.5, fill=255, width=int(w))
    im = im.resize((n, n), Image.LANCZOS).filter(ImageFilter.GaussianBlur(0.6))
    save('landing_dashes.png', white(np.asarray(im, float) / 255))
landing()

# 14. ui_ring.png - boost dial ring (UI). Use two half-clipped copies + UIGradient for the arc.
def ui_ring(n=512):
    y, x = np.mgrid[0:n, 0:n] / n - 0.5
    r = np.sqrt(x * x + y * y) * 2
    a = smoothstep(0.80, 0.81, r) * smoothstep(1.0, 0.99, r)
    save('ui_ring.png', white(a))
ui_ring()

# 15. rib_reflection.png - soft vertical streak for fake rib reflections on the water (14.0 s, 31.5 s)
def rib_refl(w=64, h=512):
    y, x = np.mgrid[0:h, 0:w].astype(float); y = y / h - 0.5; x = x / w - 0.5
    a = np.exp(-(x / 0.12) ** 2) * (1 - smoothstep(-0.5, 0.5, y)) * (0.7 + 0.3 * np.sin(y * 90))
    save('rib_reflection.png', white(np.clip(a, 0, 1), (0.75, 0.97, 1.0)))
rib_refl()
