"""Turns the poster renders into painted posters: brush (Kuwahara), grade, canvas, lettering. python3 paint.py [name]"""
from common import WORK, FONTS, work
import numpy as np, cv2, os, sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter
def F(n, px, w=None):
    f = ImageFont.truetype(os.path.join(FONTS, n), int(px))
    if w: f.set_variation_by_axes([w])
    return f
def kuwahara(im, r, q=6):
    """Smooth eight-sector Kuwahara: keeps edges, turns noise into strokes."""
    im = im.astype(np.float32) / 255; k = 2 * r + 1; y, x = np.mgrid[-r:r + 1, -r:r + 1]; g = np.exp(-(x * x + y * y) / (2 * (r / 2) ** 2)); an = np.arctan2(y, x); num = 0; den = 0
    for i in range(8):
        d = np.angle(np.exp(1j * (an - i * np.pi / 4))); w = g * np.exp(-(d / .42) ** 2) * (x * x + y * y <= r * r); w = (w / w.sum()).astype(np.float32); m = cv2.filter2D(im, -1, w); v = np.maximum(cv2.filter2D(im * im, -1, w) - m * m, 0).sum(2, keepdims=True); a = 1 / (1e-4 + v * 255) ** (q / 2); num = num + m * a; den = den + a
    return num / den
def strokes(im, seed=1):
    """Light bristle texture that follows the shapes."""
    h, w = im.shape[:2]; g = cv2.cvtColor((im * 255).clip(0, 255).astype(np.uint8), cv2.COLOR_RGB2GRAY).astype(np.float32); gx, gy = cv2.GaussianBlur(cv2.Sobel(g, 5, 1, 0), (0, 0), 9), cv2.GaussianBlur(cv2.Sobel(g, 5, 0, 1), (0, 0), 9); gx, gy = gx - 26, gy + 20; m = np.hypot(gx, gy) + 1e-3; tx, ty = (-gy / m).astype(np.float32), (gx / m).astype(np.float32)
    n = np.random.default_rng(seed).random((h, w)).astype(np.float32); n = cv2.GaussianBlur(n, (0, 0), 1.1); X, Y = np.meshgrid(np.arange(w, dtype=np.float32), np.arange(h, dtype=np.float32)); acc = 0
    for s in (-1, 1):
        x, y = X.copy(), Y.copy()
        for i in range(9): x += s * 1.6 * cv2.remap(tx, x, y, 1); y += s * 1.6 * cv2.remap(ty, x, y, 1); acc = acc + cv2.remap(n, x, y, 1, borderMode=cv2.BORDER_REFLECT)
    acc -= acc.mean(); return acc / acc.std()
def grade(a, lift, gain, sat, con, fade=1):
    l = a.mean(2, keepdims=True); a = l + (a - l) * sat; a = np.clip(a, 0, 1); a = a ** 1.0; a = .5 + (a - .5) * con; return np.clip(a * np.array(gain) + np.array(lift), 0, 1)
SET = dict(storm=("TOY RAID", (.0, .005, .02), (1.05, 1.0, .96), 1.12, 1.12), duck=("RUBBER DUCK", (.0, .01, .018), (1.0, 1.02, 1.03), 1.1, 1.14), bones=("BIG BONES", (.0, .004, .02), (1.0, 1.0, 1.04), 1.1, 1.12), battle=("BATTLE 6 V 6", (.0, .004, .016), (1.02, 1.01, .97), 1.0, 1.17))
def lettering(im, name, title):
    W, H = im.size; lay = Image.new("L", im.size, 0); d = ImageDraw.Draw(lay); words = [title]; size = 10
    while True:
        f = F("Oswald.ttf", size, 700)
        if max(d.textlength(w, font=f) for w in words) > W * .86 or size > W * .30: break
        size += 2
    y = H * .965 - size * .93 * len(words); f0 = F("Michroma.ttf", W * .034); t = "O P E R A T I O N"; tw = d.textlength(t, font=f0); d.text(((W - tw) / 2, y - W * .055), t, font=f0, fill=235)
    for i, w in enumerate(words): b = d.textbbox((0, 0), w, font=f); d.text(((W - b[2] - b[0]) / 2, y + i * size * .95 - b[1] + size * .12), w, font=f, fill=255)
    sh = lay.filter(ImageFilter.GaussianBlur(W * .02)); im = Image.composite(Image.new("RGB", im.size, (4, 6, 9)), im, sh.point(lambda v: int(v * .72)))
    g = np.linspace(0, 1, H)[:, None]; k = np.clip((g - y / H) / (.95 - y / H), 0, 1); a = np.array((242, 236, 222)) * (1 - k[..., None]) + np.array((212, 190, 156)) * k[..., None]; worn = np.asarray(Image.effect_noise((W // 2, H // 2), 60).resize((W, H)).filter(ImageFilter.GaussianBlur(1.2))).astype(float); a = np.broadcast_to(a, (H, W, 3)) * (1 - .22 * (worn > 172))[..., None]
    return Image.composite(Image.fromarray(a.clip(0, 255).astype(np.uint8)), im, lay)
def make(name):
    title, lift, gain, sat, con = SET[name]; im = np.asarray(Image.open(work(f"p_{name}.png")).convert("RGB").resize((960, 1440), Image.LANCZOS)); a = kuwahara(im, 5); a = a * .8 + .2 * im / 255; h, w = a.shape[:2]
    blur = cv2.GaussianBlur(a, (0, 0), 26); a = np.clip(1 - (1 - a) * (1 - .22 * np.maximum(blur - .25, 0)), 0, 1); a = a + .30 * (a - cv2.GaussianBlur(a, (0, 0), 2.2)); a = grade(a, lift, gain, sat, con); a = a * (1 + (.035 if name == "duck" else .022) * strokes(a)[..., None])
    if name == "storm":                                                                  # searchlights are painted in: thin haze hides them in the render
        Y, X = np.mgrid[0:h, 0:w].astype(np.float32); beams = 0
        for (x0, y0), (x1, y1), k in (((232, 742), (40, -60), .34), (((330, 640), (250, -80), .20)), ((792, 812), (905, -60), .34), ((636, 818), (820, -80), .16)):
            d = np.array((x1 - x0, y1 - y0), float); L = np.hypot(*d); d /= L; t = (X - x0) * d[0] + (Y - y0) * d[1]; o = np.abs((X - x0) * d[1] - (Y - y0) * d[0]); wd = 9 + t.clip(0) * .085; beams = beams + k * np.clip(1 - (o / wd) ** 2, 0, 1) ** .8 * np.clip(t / 12, 0, 1) * np.clip(1.15 - t / L, 0, 1) ** .7
        a = 1 - (1 - a) * (1 - beams[..., None] * np.array((1.0, .90, .70)))
    y = np.linspace(0, 1, h)[:, None, None]; x = np.linspace(-1, 1, w)[None, :, None]; a = a * (1 - .30 * np.clip((y - .60) / .4, 0, 1) ** 1.2) * (1 - .22 * x ** 4) * (1 - .25 * np.clip((.12 - y) / .12, 0, 1))
    art = Image.fromarray((a.clip(0, 1) * 255).astype(np.uint8)); art.save(work(f"art_{name}.png")); lettering(art, name, title).save(work(f"poster_{name}.png"))
if __name__ == "__main__":
    for n in sys.argv[1:] or SET: make(n)
