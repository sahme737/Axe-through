"""Airbrush + brush-stroke paint overlays, painted with PIL in projection space.
Each map is RGB: R = 'light' overlay alpha, G = 'warm/deep' overlay alpha. Works on any body colour
because the shader only lerps the body colour toward a lighter and a warmer/deeper version of itself."""
import os, math, colorsys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

S = 2048           # working size (saved at 1024)
PAINT_WRAP = {'C': True}    # options whose front map also covers the rump (bands that run all the way round)
PAINT_Y = (-2.2, 2.3); PAINT_Z = (-1.4, 3.1); PAINT_X = (-2.25, 2.25)

class Layer:
    def __init__(self, ur, vr):
        self.ur, self.vr = ur, vr
        self.a = np.zeros((S, S), np.float32)
    def px(self, u, v):
        return ((u - self.ur[0]) / (self.ur[1] - self.ur[0]) * S, (1 - (v - self.vr[0]) / (self.vr[1] - self.vr[0])) * S)
    def stroke(self, p0, p1, width, bend=0.0, alpha=1.0, head=0.35, tail=0.9, soft=2.0, mirror=False):
        """Brush flick from p0 to p1 (projection coords). bend = sideways bow as a fraction of length."""
        p0, p1 = np.array(p0, float), np.array(p1, float)
        d = p1 - p0; L = np.linalg.norm(d); n = np.array([-d[1], d[0]]) / L
        pc = (p0 + p1) / 2 + n * bend * L
        ts = np.linspace(0, 1, 40)
        left, right = [], []
        for t in ts:
            c = (1 - t) ** 2 * p0 + 2 * t * (1 - t) * pc + t * t * p1
            tg = 2 * (1 - t) * (pc - p0) + 2 * t * (p1 - pc); tg /= np.linalg.norm(tg); nn = np.array([-tg[1], tg[0]])
            w = width * (t ** head) * ((1 - t) ** tail) / ((head / (head + tail)) ** head * (tail / (head + tail)) ** tail)
            left.append(c + nn * w / 2); right.append(c - nn * w / 2)
        poly = [self.px(*p) for p in left + right[::-1]]
        im = Image.new('L', (S, S), 0); ImageDraw.Draw(im).polygon(poly, fill=255)
        if soft: im = im.filter(ImageFilter.GaussianBlur(soft))
        self.a = np.maximum(self.a, np.asarray(im, np.float32) / 255 * alpha)
        if mirror:
            self.stroke((-p0[0], p0[1]), (-p1[0], p1[1]), width, -bend, alpha, head, tail, soft, False)
    def tuft(self, root, tip, width, lobes=3, spread=0.5, alpha=1.0, bend=0.0, mirror=False, soft=2.0):
        """Feather swatch: one patch with a pointed, stepped trailing edge (several flicks from one root)."""
        root, tip = np.array(root, float), np.array(tip, float)
        d = tip - root; L = np.linalg.norm(d); n = np.array([-d[1], d[0]]) / L
        for i in range(lobes):
            k = (i - (lobes - 1) / 2) / max(lobes - 1, 1)          # -0.5 .. 0.5
            ln = 1.0 - 0.28 * abs(k) * 2 + (0.10 if i % 2 else 0.0)
            p0 = root + n * k * width * 0.45
            p1 = root + d * ln + n * k * width * spread * 2
            self.stroke(p0, p1, width * 0.62, bend=bend, alpha=alpha, head=0.45, tail=0.75, soft=soft)
        if mirror:
            self.tuft((-root[0], root[1]), (-tip[0], tip[1]), width, lobes, spread, alpha, -bend, False, soft)
    def blob(self, c, r, alpha=1.0, power=2.0, angle=0.0):
        """Airbrushed soft ellipse (r = (ru, rv))."""
        ys, xs = np.mgrid[0:S, 0:S].astype(np.float32)
        u = self.ur[0] + xs / S * (self.ur[1] - self.ur[0]); v = self.vr[0] + (1 - ys / S) * (self.vr[1] - self.vr[0])
        t = math.radians(angle); du, dv = u - c[0], v - c[1]
        a = du * math.cos(t) + dv * math.sin(t); b = -du * math.sin(t) + dv * math.cos(t)
        e = (np.abs(a) / r[0]) ** power + (np.abs(b) / r[1]) ** power
        self.a = np.maximum(self.a, alpha * np.exp(-e * 1.6).astype(np.float32))
    def band(self, v_edge, soft=0.05, alpha=1.0):
        """Everything below v_edge (a 'dipped' colour block) with an airbrushed edge."""
        ys = np.arange(S, dtype=np.float32)[:, None]
        v = self.vr[0] + (1 - ys / S) * (self.vr[1] - self.vr[0])
        t = np.clip((v_edge + soft - v) / (2 * soft), 0, 1); t = t * t * (3 - 2 * t)
        self.a = np.maximum(self.a, np.broadcast_to(alpha * t, (S, S)))
    def erase(self, other, k=1.0):
        self.a = self.a * (1 - np.clip(other.a * k, 0, 1))

def save(path, light, warm):
    arr = np.zeros((S, S, 3), np.uint8)
    arr[..., 0] = np.clip(light.a, 0, 1) * 255; arr[..., 1] = np.clip(warm.a, 0, 1) * 255
    Image.fromarray(arr, 'RGB').resize((1024, 1024), Image.LANCZOS).save(path)

def paint_colours(rgb, light_amt=0.55, warm_shift=18.0, warm_val=0.90, warm_sat=0.12):
    r, g, b = [x / 255 for x in rgb]
    light = tuple(int(255 * (c + (1 - c) * light_amt)) for c in (r, g, b))
    h, s, v = colorsys.rgb_to_hsv(r, g, b)
    hd = h * 360
    # move the hue toward red-orange (20 deg) by the short way round, capped
    diff = ((20 - hd + 180) % 360) - 180
    hd = (hd + max(-warm_shift, min(warm_shift, diff))) % 360
    wr, wg, wb = colorsys.hsv_to_rgb(hd / 360, min(1, s + warm_sat), v * warm_val)
    return light, (int(wr * 255), int(wg * 255), int(wb * 255))

# ------------------------------------------------------------------ designs
def design_A(outdir):
    """Trailer match v3: layered airbrushed cream washes, orange brushed feather line work in scalloped
    rows on the wing, orange shading wrapping under wing and chest, a few soft spots near the tail.
    The free wing tips are a separate plain-colour piece in game, so the cream stops before them."""
    SOFT = 16
    def line(Lr, p0, p1, w=0.07, bend=0.08, alpha=0.95, mirror=False):
        Lr.stroke(p0, p1, w, bend=bend, alpha=alpha, head=0.30, tail=1.1, soft=5, mirror=mirror)
    def scallops(Lr, p, q, n, w=0.06, bend=-0.42):
        p, q = np.array(p, float), np.array(q, float)
        for i in range(n):
            a_, b_ = p + (q - p) * i / n, p + (q - p) * (i + 1) / n
            Lr.stroke(a_, b_, w, bend=bend, alpha=0.92, head=0.55, tail=0.55, soft=5)
    Ls, Wa, Wl = Layer(PAINT_Y, PAINT_Z), Layer(PAINT_Y, PAINT_Z), Layer(PAINT_Y, PAINT_Z)
    # --- cream: wing shoulder wash + brighter brushed layer, running part-way down the feathers
    Ls.blob((0.42, 0.12), (0.90, 0.46), 0.70, angle=20, power=2.2)
    Ls.tuft((-0.30, -0.02), (0.95, 0.40), 0.80, lobes=3, spread=0.42, alpha=0.95, soft=SOFT)
    for p0, p1, w in (((0.55, -0.22), (1.36, -0.02), 0.22), ((0.60, 0.00), (1.40, 0.32), 0.22), ((0.55, 0.22), (1.24, 0.64), 0.21)):
        Ls.stroke(p0, p1, w, alpha=0.95, head=0.5, tail=0.7, soft=10)
    # --- cream: chest / flank wash with a dry-brushed lower edge, small patch by the tail, tail tip
    Ls.blob((-1.05, -0.25), (0.52, 0.50), 0.65, power=2.2)
    Ls.tuft((-1.40, 0.25), (-0.80, -0.78), 0.66, lobes=5, spread=0.46, alpha=0.92, bend=0.10, soft=SOFT)
    Ls.blob((1.25, -0.50), (0.46, 0.26), 0.68, angle=28, power=2.2)
    Ls.stroke((1.60, 0.72), (1.94, 1.14), 0.17, alpha=0.95, soft=10)
    # --- warm airbrush wrapping under the wing, under the chest, tail root, keel
    Wa.blob((0.90, -0.44), (1.05, 0.28), 0.72, angle=18)
    Wa.blob((-0.85, -0.92), (0.85, 0.26), 0.55, angle=-12)
    Wa.blob((1.80, 0.50), (0.36, 0.50), 0.62, angle=62)
    Wa.blob((0.0, -1.12), (1.9, 0.28), 0.45)
    # --- warm brushed line work: feather edges, scalloped rows on the shoulder, flank flicks, tail
    line(Wl, (0.25, -0.38), (1.62, -0.06), 0.13, 0.08)
    line(Wl, (0.62, -0.10), (1.60, 0.24), 0.10, 0.05)
    line(Wl, (0.58, 0.16), (1.40, 0.66), 0.10, 0.05)
    scallops(Wl, (-0.30, -0.20), (-0.02, 0.40), 3)
    scallops(Wl, (0.06, -0.26), (0.36, 0.46), 4)
    scallops(Wl, (0.42, -0.26), (0.70, 0.50), 4)
    line(Wl, (-1.38, 0.02), (-0.98, -0.62), 0.11, 0.16, 0.9)
    line(Wl, (-0.98, -0.30), (-0.42, -0.86), 0.12, 0.14, 0.9)
    line(Wl, (-0.50, -0.50), (0.02, -0.90), 0.09, 0.14, 0.9)
    line(Wl, (1.50, 0.34), (1.90, 1.00), 0.09, 0.08)
    line(Wl, (1.36, 0.10), (1.74, 0.62), 0.07, 0.10)
    # --- a few soft spots near the tail
    for c, r in (((1.18, -0.50), 0.055), ((1.40, -0.40), 0.045), ((1.30, -0.66), 0.04), ((1.56, -0.22), 0.04), ((1.02, -0.72), 0.035)):
        Wl.blob(c, (r, r), 0.85, power=2.0)
    Ls.erase(Wl); Wa.erase(Ls); Wa.a = np.maximum(Wa.a, Wl.a)
    save(os.path.join(outdir, 'A_side.png'), Ls, Wa)
    # front: chest wash + brushed lower edge, orange shade wrapping under the chest
    Lf, Wf = Layer(PAINT_X, PAINT_Z), Layer(PAINT_X, PAINT_Z)
    Lf.blob((0, 0.10), (0.62, 0.52), 0.68, power=2.2)
    Lf.tuft((0.0, 0.60), (0.0, -0.52), 0.90, lobes=5, spread=0.42, alpha=0.92, soft=SOFT)
    Wf.blob((0, -0.98), (1.35, 0.34), 0.58)
    Wf.erase(Lf)
    save(os.path.join(outdir, 'A_front.png'), Lf, Wf)
    # top: tail
    Lt, Wt = Layer(PAINT_X, PAINT_Y), Layer(PAINT_X, PAINT_Y)
    Wt.blob((0, 1.75), (0.42, 0.42), 0.60)
    Lt.stroke((0.0, 1.32), (0.0, 2.00), 0.22, alpha=0.95, soft=10)
    Wt.erase(Lt)
    for sx in (-1, 1):
        Wt.blob((sx * 0.30, 1.52), (0.045, 0.045), 0.85); Wt.blob((sx * 0.20, 1.24), (0.04, 0.04), 0.85)
    save(os.path.join(outdir, 'A_top.png'), Lt, Wt)

def design_B(outdir):
    """Clean classic: airbrush only + one wing-tip accent."""
    Ls, Ws = Layer(PAINT_Y, PAINT_Z), Layer(PAINT_Y, PAINT_Z)
    Ws.blob((0.2, -1.15), (2.2, 0.42), 0.50)
    Ws.blob((1.85, 0.95), (0.40, 0.55), 0.55, angle=65)
    Ls.blob((0.35, 0.10), (0.70, 0.36), 0.42, angle=18)
    save(os.path.join(outdir, 'B_side.png'), Ls, Ws)
    Lf, Wf = Layer(PAINT_X, PAINT_Z), Layer(PAINT_X, PAINT_Z)
    Wf.blob((0, -1.15), (1.6, 0.42), 0.50)
    Lf.blob((0, 0.20), (0.55, 0.42), 0.40)
    save(os.path.join(outdir, 'B_front.png'), Lf, Wf)
    Lt, Wt = Layer(PAINT_X, PAINT_Y), Layer(PAINT_X, PAINT_Y)
    Wt.blob((0, 1.9), (0.45, 0.45), 0.55)
    save(os.path.join(outdir, 'B_top.png'), Lt, Wt)

def design_C(outdir):
    """Hero: bold two-tone - light 'dipped' belly all the way round, deep wing feathers with light tips, deep tail."""
    EDGE = -0.24
    Ls, Ws = Layer(PAINT_Y, PAINT_Z), Layer(PAINT_Y, PAINT_Z)
    Ls.band(EDGE, 0.05, 0.95)
    Ws.blob((1.84, 0.80), (0.36, 0.50), 0.90, angle=62)            # tail
    for p0, p1, w in (((0.40, -0.25), (1.55, 0.03), 0.30), ((0.47, -0.08), (1.60, 0.39), 0.30), ((0.46, 0.10), (1.41, 0.74), 0.28)):
        Ws.stroke(p0, p1, w, alpha=1.0, head=0.5, tail=0.5)
    Ws.blob((0.22, 0.04), (0.62, 0.38), 0.95, angle=18, power=3.0)  # wing shoulder
    T = Layer(PAINT_Y, PAINT_Z)
    for p0, p1, w in (((1.14, -0.08), (1.56, 0.03), 0.14), ((1.18, 0.22), (1.61, 0.40), 0.14), ((1.04, 0.48), (1.42, 0.75), 0.13)):
        T.stroke(p0, p1, w, alpha=1.0, head=0.6, tail=0.5)
    Ls.erase(Ws); Ls.a = np.maximum(Ls.a, T.a)
    Ws.erase(Ls)
    save(os.path.join(outdir, 'C_side.png'), Ls, Ws)
    Lf, Wf = Layer(PAINT_X, PAINT_Z), Layer(PAINT_X, PAINT_Z)
    Lf.band(EDGE, 0.05, 0.95)
    save(os.path.join(outdir, 'C_front.png'), Lf, Wf)
    Lt, Wt = Layer(PAINT_X, PAINT_Y), Layer(PAINT_X, PAINT_Y)
    Wt.blob((0, 1.86), (0.42, 0.40), 0.90)
    save(os.path.join(outdir, 'C_top.png'), Lt, Wt)

DESIGNS = {'A': design_A, 'B': design_B, 'C': design_C}

def ensure(opt, outdir='/tmp/duck/paint'):
    os.makedirs(outdir, exist_ok=True)
    p = os.path.join(outdir, f'{opt}_side.png')
    if not os.path.exists(p) or os.path.getmtime(p) < os.path.getmtime(os.path.abspath(__file__)):
        DESIGNS[opt](outdir)
    return {k: os.path.join(outdir, f'{opt}_{k}.png') for k in ('side', 'front', 'top')}
